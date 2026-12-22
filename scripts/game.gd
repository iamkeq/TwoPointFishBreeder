extends Node
## The shop's money, calendar, stockroom, fish storage and monthly accounts (autoload "Game").
## The world (tanks, shelves, customers) lives in the scene; this is just the books.

const Data := preload("res://scripts/data.gd")
const FishData := preload("res://scripts/fish_data.gd")
const Genetics := preload("res://scripts/genetics.gd")
const Goals := preload("res://scripts/goals.gd")
const Challenges := preload("res://scripts/challenges.gd")
const Profile := preload("res://scripts/profile.gd")
const Branches := preload("res://scripts/branches.gd")

signal money_changed
signal day_passed
signal month_ended(report: Dictionary)
signal stock_changed
signal fish_changed
signal speed_changed
signal notify(text: String)
signal staff_changed
signal loans_changed
signal plots_changed
signal started
signal show_result(result: Dictionary)
## A shopper wants a 4★+ fish: {customer, tank, fish, price}. You say yes or no.
signal sale_asked(req: Dictionary)
## That request is over (answered, or the shopper gave up waiting).
signal sale_ask_done(customer: Node)
## A new fry good enough for a Show Tank: {fish, old (the fish it would replace, or {}), bar}.
signal show_fry_offer(offer: Dictionary)
signal goals_changed
signal autosave_wanted
signal awards_changed
## Fish from the market arrived; the world puts them in holding tanks (see main.gd).
signal fish_delivered(fish: Array)
## A challenge was won or ran out of time.
signal challenge_over(won: bool)
## A tank got a problem or had one fixed.
signal issues_changed
signal branches_changed
## Fish were ordered from the market.
signal orders_changed

## Real seconds per game day at 1x speed.
const DAY_SECONDS := 20.0
const DAYS_PER_MONTH := 30
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]
const SPEEDS := [0.0, 1.0, 2.0, 4.0]

var money: int = Data.START_MONEY
var day := 1
var month := 0
var year := 1
var abs_day := 1
## Paused until a start is chosen (see choose_start).
var speed := 0
## True while the start screen or the game menu is up: time stands still, whatever the speed.
var hold := false
## The last speed you played at (not saved, kept across new games): a new game starts at it.
var preferred_speed := 1
## On show day with nothing entered, enter your best eligible fish from storage.
var auto_enter_shows := true
## Fish of this many stars or more need your OK before a shopper can buy one.
const ASK_STARS := 4
## Pause the game while a shopper is waiting for your OK.
var pause_on_ask := true
## Sell a 4★+ fish without asking when you'd still have another of the same kind and sex
## outside the breeding tanks.
var auto_sell_spares := false
## Shoppers never ask for a 4★+ fish that's your only one of its kind and sex at 4★+.
var keep_only_top := true
## Room styles chosen in Build > Decor: "floor_<room>" (Data.FLOORS key), "wall_<room>"
## (HTML colour), "finish_<room>" (Data.WALL_FINISHES key). Rooms: show, back, hall.
var decor: Dictionary = {}
## 0..100, rises with happy customers, falls with disappointed ones.
var reputation := 50.0
var marketing := ""

## Product id -> units waiting in the back room for the shelves.
var stockroom := {}
## Auto-buy: product id -> keep at least this many units (stockroom + on order). 0/missing = off.
var auto_restock := {}
## Sales: species id (fish) or "p:" + product id -> percent off (10, 25 or 50). Cheaper, and
## shoppers are more likely to buy, so you can clear what you have too many of.
var sales := {}
## The game log (Menu > Game log): what happened, newest last, each "[time] [kind] text".
## Kept in the save so a problem can still be traced after loading. See add_log().
var game_log: Array = []
const LOG_MAX := 600
var _shopper_no := 0
## Recent pop-up notices for the Notices panel, newest last: {"time", "text", "fish": id or -1}.
var notices: Array = []
const NOTICES_MAX := 150
## How many notices came in since you last opened the Notices panel.
var unread_notices := 0
## [{"product" or "species", "units"/"stars", "arrives": abs_day}]
var pending_orders: Array = []
## Fish waiting in the back room (not in any tank): {"id", "species", "stars"}.
var fish_storage: Array = []

## Hired staff: {"id", "role", "name", "wage"}.
var staff: Array = []
var _next_staff_id := 1

## Loans being paid off: {"id", "name", "amount", "owed", "monthly"}.
var loans: Array = []
var extra_loans_taken := 0
## Plots bought ("west", "east", "back").
var owned_plots: Array = []
## Trophies from fish shows (top 3): {title, place, grand, day, fish}. Shown in the Hall of Fame.
var awards: Array = []
## Retired fish taken off their bowl shelves: kept as a record (with "archived_day").
var retired_archive: Array = []
## The First steps checklist is folded down to its title bar.
var steps_minimized := false
var start_choice := ""
## Testing: months roll on without pausing for the report.
var autoplay := false
var _next_loan_id := 1

var stats := {}
## Lifetime counts for goals and achievements.
var totals := {"customers": 0, "fish_sold": 0, "items_sold": 0, "fish_bred": 0, "profit": 0,
	"mutations": 0, "best_stars": 0, "shows_won": 0, "grand_won": 0, "loans_paid": 0, "retired": 0,
	"fish_income": 0, "perfect_months": 0, "underdog_wins": 0, "perfect_fish": 0, "issues_fixed": 0}
## Challenge games (see challenges.gd): the challenge id ("" for free play), the day it
## started, and "active", "won" or "failed".
var challenge := ""
var challenge_start := 1
var challenge_state := ""
## Set before a new game to start straight into this challenge (Try again).
var retry_challenge := ""
## Mono-Species: the species picked (at random) for this game's challenge.
var challenge_species := ""
## Why the challenge was lost ("" = not lost, or ran out of time): a key of Challenges.FAIL_TEXT.
var challenge_fail := ""
## Perks picked for this game (free play, see Challenges.PERKS) and one-time ones used up.
var perks: Array = []
var perks_used: Array = []
## Branch shops across town (see branches.gd).
var branches: Array = []
## A power cut today (Power Outage challenge): no customers come in.
var blackout := false
## The world fills this in: Callable returning how many kinds of fish are for sale now.
var kinds_probe: Callable
## The world puts a fish back in the tank it was entered from: (fish, tank number, its old
## keep value) -> the tank's name, or "" if it couldn't (gone or full).
var show_home_probe: Callable
## main.gd: the Show Tanks (so shows can auto-enter their fish).
var show_tanks_probe: Callable

## "species:variety" of every non-common variety bred so far (the breeding book).
var discovered: Array = []
## Varieties you got at a show (Grand Show unlocks, prize fish): shown in the Breeding book,
## but not counted as bred.
var book_won: Array = []
## Tank decorations bought (Data.TANK_THEMES keys): each is paid for once, then free in any tank.
var owned_themes: Array = []
## "species:variety" of show-locked varieties won so far.
var unlocked: Array = []
var achievements_done: Array = []
## Goal star ratings reached (0..3).
var stars_earned := 0
## The fish entered in the next show (held there until the show), or {}.
var show_entry: Dictionary = {}
var show_number := 1
var last_show: Dictionary = {}
var last_report := {}
var history: Array = []

var _day_t := 0.0
var _next_fish_id := 1


## A save waiting to be applied when the main scene (re)loads (see save_game.gd).
var pending_load: Dictionary = {}
var _fresh: Dictionary = {}


## The in-game time: "Y1 Jan 3 14:05" (the shop's day runs 8:00 to 20:00).
func clock_text() -> String:
	var mins := int(8 * 60 + clampf(_day_t / DAY_SECONDS, 0.0, 1.0) * 12 * 60)
	return "Y%d %s %d %02d:%02d" % [year, MONTHS[month].substr(0, 3), day, mins / 60, mins % 60]


## Add a line to the game log. `kind`: a short tag (notice, shopper, sale, build, fish, staff...).
func add_log(kind: String, text: String) -> void:
	game_log.append("[%s] [%s] %s" % [clock_text(), kind, text])
	if game_log.size() > LOG_MAX:
		game_log = game_log.slice(game_log.size() - LOG_MAX)


## A number for each shopper, so the log can follow one through the shop.
func next_shopper() -> int:
	_shopper_no += 1
	return _shopper_no


## The log as text to paste into feedback: a summary of the game, then the log, oldest first.
func log_report(lines: int = 300) -> String:
	var out: Array = [
		"Fins and Fortune %s · game log" % ProjectSettings.get_setting("application/config/version", "?"),
		"Now: %s · day %d · money $%d · reputation %d · staff %d · challenge %s" % [clock_text(), abs_day, money, int(reputation), staff.size(), challenge if challenge != "" else "none"],
		"Sales: %s · auto-buy: %s" % [str(sales), str(auto_restock)],
		"",
	]
	out.append_array(game_log.slice(maxi(0, game_log.size() - lines)))
	return "\n".join(PackedStringArray(out))


func _ready() -> void:
	notify.connect(func(t):
		add_log("notice", t)
		notices.append({"time": clock_text(), "text": t, "fish": -1})
		if notices.size() > NOTICES_MAX:
			notices = notices.slice(notices.size() - NOTICES_MAX)
		unread_notices += 1)
	# Symbols (♂ ♀ ★ ♛ ...) come from the bundled DejaVu font when the default font lacks
	# them. Desktops would find them in system fonts, but browsers have none.
	var dejavu: Font = load("res://assets/fonts/DejaVuSans.ttf")
	if dejavu and ThemeDB.fallback_font and not ThemeDB.fallback_font.fallbacks.has(dejavu):
		var fb := ThemeDB.fallback_font.fallbacks
		fb.append(dejavu)
		ThemeDB.fallback_font.fallbacks = fb
	_reset_stats()
	_fresh = to_dict()


## Back to a brand new game (before the main scene reloads for one).
func reset() -> void:
	from_dict(_fresh.duplicate(true))
	pending_load = {}
	speed = 0  # not saved, so it would carry over from the last game
	hold = false


## Everything worth keeping, as plain data for JSON.
func to_dict() -> Dictionary:
	var d := {}
	for key in SAVED:
		var v: Variant = get(key)
		d[key] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	return d


func from_dict(d: Dictionary) -> void:
	for key in SAVED:
		if d.has(key):
			var v: Variant = d[key]
			set(key, v.duplicate(true) if (v is Dictionary or v is Array) else v)
	if not d.has("sales"):
		sales = {}
	if not d.has("book_won"):
		book_won = unlocked.duplicate()  # older saves: Grand Show unlocks go in the book
	if not d.has("decor"):
		decor = {}
	if not d.has("owned_themes"):
		owned_themes = []  # older saves: the tanks' own decorations count as bought when they load
	if not d.has("challenge_species"):
		challenge_species = ""
	if not d.has("game_log"):
		game_log = []
	if not d.has("notices"):
		notices = []
	if not d.has("first_steps"):
		first_steps = ["keeper", "bred_on_show", "goldfish", "second_tank"]  # saves from before the checklist
	# Species taken out of the game (discus) leave old saves.
	fish_storage = fish_storage.filter(func(f): return Data.SPECIES.has(f.get("species", "")))
	if not show_entry.is_empty() and not Data.SPECIES.has(show_entry.get("species", "")):
		show_entry = {}
	if not d.has("awards"):
		# Saves from before the Hall of Fame: a gold trophy for each show already won.
		awards = []
		for i in int(totals.get("shows_won", 0)):
			awards.append({"title": "Fish Show", "place": 1, "grand": false, "fish": "", "day": 0})
	Genetics.recipe_bonus = 0.02 if has_perk("lucky") else 0.0
	money_changed.emit()
	staff_changed.emit()
	loans_changed.emit()
	fish_changed.emit()
	stock_changed.emit()
	speed_changed.emit()


const SAVED := ["money", "day", "month", "year", "abs_day", "reputation", "marketing", "stockroom",
	"pending_orders", "fish_storage", "staff", "_next_staff_id", "loans", "extra_loans_taken", "owned_plots",
	"start_choice", "_next_loan_id", "stats", "last_report", "history", "totals", "discovered", "book_won", "unlocked",
	"achievements_done", "stars_earned", "show_entry", "show_number", "last_show", "_day_t", "_next_fish_id",
	"showcase_peak", "first_steps", "awards", "steps_minimized", "retired_archive", "auto_restock", "sales", "game_log", "_shopper_no", "notices",
	"challenge", "challenge_start", "challenge_state", "challenge_fail", "perks", "perks_used", "blackout", "branches",
	"auto_enter_shows", "pause_on_ask", "auto_sell_spares", "keep_only_top", "decor", "challenge_species", "owned_themes"]


## Percent off for a fish species or "p:" + product id (0 = full price).
func sale_pct(key: String) -> int:
	return int(sales.get(key, 0))


## Percent off a fish: its species' sale or its star level's ("s:" + stars), whichever is bigger.
func fish_sale_pct(f: Dictionary) -> int:
	return maxi(sale_pct(String(f.get("species", ""))), sale_pct("s:%d" % int(f.get("stars", 0))))


func set_sale(key: String, pct: int) -> void:
	if pct <= 0:
		sales.erase(key)
	else:
		sales[key] = pct
	fish_changed.emit()
	stock_changed.emit()


func time_scale() -> float:
	return 0.0 if hold else SPEEDS[speed]


func set_speed(s: int) -> void:
	if rule("speed_lock", false) and s != 1 and speed == 1:
		notify.emit("Challenge rule: normal speed only")
		speed_changed.emit()
		return
	speed = clampi(s, 0, SPEEDS.size() - 1)
	if speed > 0 and not autoplay:
		preferred_speed = speed
	speed_changed.emit()


func date_text() -> String:
	return "%d %s, Year %d" % [day, MONTHS[month], year]


## The date of day number `n` (abs_day 1 is 1 January, Year 1).
static func date_of(n: int) -> String:
	var d := maxi(n, 1) - 1
	return "%d %s, Year %d" % [d % DAYS_PER_MONTH + 1, MONTHS[(d / DAYS_PER_MONTH) % 12], d / (DAYS_PER_MONTH * 12) + 1]


func day_fraction() -> float:
	return _day_t / DAY_SECONDS


func _process(delta: float) -> void:
	if speed == 0 or hold:
		return
	_day_t += delta * time_scale()
	while _day_t >= DAY_SECONDS:
		_day_t -= DAY_SECONDS
		_next_day()


## Rainbow Shop: days in a row with enough kinds of fish on sale (best run in "rainbow_days").
func _rainbow_day() -> void:
	var need := int(rule("rainbow_kinds", 0))
	if need <= 0 or not kinds_probe.is_valid():
		return
	var streak := int(totals.get("rainbow_streak", 0))
	var now := int(kinds_probe.call())
	streak = streak + 1 if now >= need else 0
	if streak == 0 and int(totals.get("rainbow_streak", 0)) > 0:
		notify.emit("Rainbow Shop: only %d kinds on sale today, the run starts again" % now)
	totals["rainbow_streak"] = streak
	totals["rainbow_days"] = maxi(int(totals.get("rainbow_days", 0)), streak)


func _next_day() -> void:
	day += 1
	abs_day += 1
	add_log("day", "--- New day %d: $%d, reputation %d, %d fish in storage" % [abs_day, money, int(reputation), fish_storage.size()])
	blackout = rule("blackouts", false) and randf() < 0.25
	if blackout:
		notify.emit("⚡ Power cut! No customers today, and the tanks are running on batteries.")
	_unhappy_summary()
	_rainbow_day()
	_deliver_orders()
	_auto_restock()
	_age_storage()
	if abs_day >= next_show_day():
		_run_show()
	else:
		_show_reminder()
	_branch_day()
	check_goals()
	if day > DAYS_PER_MONTH:
		_end_month()
	_check_challenge()
	day_passed.emit()


# --- Money ---------------------------------------------------------------------------

func can_afford(amount: int) -> bool:
	return money >= amount


## Pay `amount` for `category` (see _reset_stats). False (and nothing spent) if short.
func spend(amount: int, category: String) -> bool:
	if amount > money:
		notify.emit("Not enough money!")
		return false
	money -= amount
	stats["expenses"][category] = int(stats["expenses"].get(category, 0)) + amount
	money_changed.emit()
	return true


func earn(amount: int, category: String) -> void:
	money += amount
	stats["income"][category] = int(stats["income"].get(category, 0)) + amount
	money_changed.emit()


## Why customers left empty-handed (shown over their heads, daily and in Reports).
const UNHAPPY_REASONS := {
	"no_fish": "No fish for sale",
	"no_species": "Couldn't find the fish they wanted",
	"no_match": "Found their kind of fish, but not at a star level they buy",
	"not_tempted": "Didn't like the fish",
	"no_tank": "No fish tanks to look at",
	"empty_shelf": "Supply shelves empty",
	"no_shelf": "No supplies shelf",
	"till": "No one at the till",
}
const UNHAPPY_TIPS := {
	"no_fish": "put grown fish in the showroom tanks",
	"no_species": "stock the kinds people ask for (see the monthly report)",
	"no_match": "families buy 1-3★, bargain hunters 1-2★, collectors 4★+ or bred varieties: stock a spread",
	"not_tempted": "cleaner, fuller, better-looking tanks sell more",
	"no_tank": "add display tanks to the showroom",
	"empty_shelf": "a Stocker keeps the shelves full (and order supplies)",
	"no_shelf": "build a supplies shelf in the showroom",
	"till": "hire another Cashier",
}
var _unhappy_today := {}
## A "perfect month": at most this many disappointed customers, out of at least PERFECT_CUSTOMERS.
const PERFECT_ALLOWANCE := 3
const PERFECT_CUSTOMERS := 40
## Reputation at the start of the day (to say when it drops).
var _rep_at_dawn := -1.0


func note_unhappy(why: String, favourite: String = "", want: String = "") -> void:
	add_stat("why_" + why)
	# Fish shoppers who never found the kind they wanted, by species (for the monthly report).
	if favourite != "" and why in ["no_species", "no_match", "no_fish", "no_tank"]:
		var missed: Dictionary = stats.get("missed_species", {})
		missed[favourite] = int(missed.get(favourite, 0)) + 1
		stats["missed_species"] = missed
		# ...and exactly what they were after ("1-3★ Guppy"), for the Wanted alert.
		if want != "":
			var mw: Dictionary = stats.get("missed_wants", {})
			mw[want] = int(mw.get(want, 0)) + 1
			stats["missed_wants"] = mw
	_unhappy_today[why] = int(_unhappy_today.get(why, 0)) + 1
	# Perfect Month: say so for each one, up to the one that spoils the month.
	if challenge == "perfect_month" and challenge_state == "active" and int(stats.get("unhappy", 0)) <= PERFECT_ALLOWANCE + 1:
		var n := int(stats.get("unhappy", 0))
		var left := PERFECT_ALLOWANCE - n
		notify.emit("Perfect Month: %d disappointed this month (%s)." % [n,
			"%d more allowed" % left if left > 0 else ("that's the last one allowed" if left == 0 else "this month won't count, try next month")])


## "Yesterday 4 customers left unhappy: 3 no fish for sale, 1 ..." plus a tip for the top reason.
func _unhappy_summary() -> void:
	var n := 0
	for k in _unhappy_today:
		n += int(_unhappy_today[k])
	var change := 0 if _rep_at_dawn < 0.0 else int(round(reputation - _rep_at_dawn))
	_rep_at_dawn = reputation
	# One grumpy customer isn't news, unless it cost a noticeable bit of reputation.
	var rep_note := "Reputation down %d%%. " % -change if change <= -2 else ""
	if n == 0 or (n < 2 and rep_note == ""):
		_unhappy_today.clear()
		return
	var keys := _unhappy_today.keys()
	keys.sort_custom(func(a, b): return _unhappy_today[a] > _unhappy_today[b])
	var total := 0
	var parts: Array = []
	for k in keys:
		total += int(_unhappy_today[k])
		parts.append("%d %s" % [_unhappy_today[k], UNHAPPY_REASONS[k].to_lower()])
	notify.emit(rep_note + "Yesterday %d customer%s left unhappy: %s. Tip: %s." % [total, "" if total == 1 else "s",
		", ".join(parts), UNHAPPY_TIPS[keys[0]]])
	_unhappy_today.clear()


func add_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
	if totals.has(key) or key.begins_with("sold_") or key.begins_with("want_") or key.begins_with("soldv_"):
		totals[key] = int(totals.get(key, 0)) + amount


func change_reputation(amount: float) -> void:
	reputation = clampf(reputation + amount, 0.0, 100.0)


## A "First steps" item done: pay its reward once.
func finish_step(id: String, text: String, reward: int) -> void:
	if first_steps.has(id):
		return
	first_steps.append(id)
	earn(reward, "goal_rewards")
	notify.emit("✔ First step done: %s (+$%d)" % [text, reward])


## How far each visit pulls reputation toward 100 (happy) or 0 (disappointed). Over
## time reputation settles at about the share of customers who leave happy, so a shop
## where 1 in 4 leaves disappointed sits near 75%. Bonuses (new varieties, show wins)
## lift it for a while and then wear off.
const REP_PULL := 0.02


func rate_visit(happy: bool) -> void:
	var pull := REP_PULL
	if happy and has_perk("rep_gain"):
		pull *= 1.02
	elif not happy and has_perk("thick_skin"):
		pull *= 0.9
	reputation = clampf(reputation + ((100.0 if happy else 0.0) - reputation) * pull, 0.0, 100.0)


# --- Fish ----------------------------------------------------------------------------

## A new fish. Variety defaults to a random common one, sex to random, age to adult.
func new_fish(species: String, stars: int, variety: String = "", sex: String = "", age: int = FishData.ADULT_AGE) -> Dictionary:
	if variety == "":
		var c := FishData.commons(species)
		variety = c[randi() % c.size()]
	if sex == "":
		sex = "m" if randf() < 0.5 else "f"
	var f := {"id": _next_fish_id, "species": species, "variety": variety, "sex": sex,
		"stars": clampi(stars, 1, 5), "age": age, "gen": 0}
	_next_fish_id += 1
	Genetics.ensure_traits(f)
	return f


## Fry from a breeding tank: give them ids, put them in storage and fill in the book.
func add_bred(fry: Array) -> void:
	Sfx.play("breed")
	for f in fry:
		f["id"] = _next_fish_id
		_next_fish_id += 1
		fish_storage.append(f)
		var key: String = f["species"] + ":" + f["variety"]
		var v := FishData.variety(f["species"], f["variety"])
		if v["kind"] != "common" and not discovered.has(key):
			discovered.append(key)
			var bonus := 100 if v["kind"] == "mutation" else 40 * int(pow(2, int(v.get("gen", 1)) - 1))
			earn(bonus, "discoveries")
			change_reputation(4.0 if v["kind"] == "mutation" else 2.0)
			notify.emit("New variety bred: %s! (+$%d) Open Notices (N) to find it." % [FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), bonus])
			notices[-1]["fish"] = int(f["id"])  # the Notices panel can show you where it is now
			if v["kind"] == "mutation":
				totals["mutations"] = int(totals["mutations"]) + 1
			# The first of a new variety is held back from auto-stock and bulk selling until you
			# put it in a display tank yourself (or decide what to do with it).
			for g in fry:
				if g["species"] + ":" + g["variety"] == key:
					g["new_find"] = true
					g["found_day"] = abs_day
	add_stat("fish_bred", fry.size())
	for f in fry:
		if Genetics.is_perfect(f):
			totals["perfect_fish"] = int(totals.get("perfect_fish", 0)) + 1
			notify.emit("✦ A perfect fish! %s with every trait %d or more." % [FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), Genetics.PERFECT])
	fish_changed.emit()


## Fish in storage get a day older: fry grow up (their stars show once they're adults) and
## old fish die.
func _age_storage() -> void:
	for f in fish_storage.duplicate():
		var was_fry := not FishData.is_adult(f)
		if age_fish(f, "storage"):
			fish_storage.erase(f)
		elif was_fry and FishData.is_adult(f) and f.get("bred", false):
			totals["best_stars"] = maxi(int(totals["best_stars"]), int(f["stars"]))
	fish_changed.emit()


## Only a fish that has placed at a show (a ribbon) can retire to the Hall of Fame.
static func can_retire(f: Dictionary) -> bool:
	return FishData.is_adult(f) and int(f.get("ribbon", 0)) > 0


## Fish that died today: [fish, where].
var _deaths: Array = []


## A fish gets a day older. True if it died of old age (the caller takes it out).
## A valuable fish (4+ stars, a show ribbon, or `important`: one in a breeding tank) gets a
## warning near the end.
func age_fish(f: Dictionary, where: String, important: bool = false) -> bool:
	f["age"] = int(f.get("age", 0)) + 1
	var left := FishData.days_left(f)
	if left <= 0:
		if _deaths.is_empty():
			_report_deaths.call_deferred()
		_deaths.append([f, where])
		add_stat("fish_died")
		return true
	if left <= FishData.OLD_WARN_DAYS and not f.get("old_warned", false) and FishData.is_adult(f) \
			and (important or int(f["stars"]) >= 4 or int(f.get("ribbon", 0)) > 0):
		f["old_warned"] = true
		var keep := "Put it in the Hall of Fame to keep it forever." if owned_plots.has("hall") \
			else "Buy the Hall of Fame (Expand) to keep fish like this forever."
		if important and int(f["stars"]) < 4 and int(f.get("ribbon", 0)) == 0:
			keep = "Breed a replacement soon."
		notify.emit("%s (%s) is getting old: %d days left. %s" % [fish_label(f), where, left, keep])
	return false


func _report_deaths() -> void:
	if _deaths.is_empty():
		return
	if _deaths.size() == 1:
		var d: Array = _deaths[0]
		notify.emit("%s died of old age (%s)" % [FishData.full_name(d[0], Data.SPECIES[d[0]["species"]]["name"]), d[1]])
	else:
		var names := {}
		for d in _deaths:
			var n := FishData.full_name(d[0], Data.SPECIES[d[0]["species"]]["name"])
			names[n] = int(names.get(n, 0)) + 1
		var parts: Array[String] = []
		for n in names:
			parts.append(("%d x %s" % [names[n], n]) if names[n] > 1 else n)
		notify.emit("%d fish died of old age: %s" % [_deaths.size(), ", ".join(parts)])
	_deaths.clear()


## Every fish you own that is out of the tanks (the world adds tank fish when asked).
func all_storage_adults() -> Array:
	return fish_storage.filter(func(f): return FishData.is_adult(f))


func store_fish(fish: Dictionary) -> void:
	fish_storage.append(fish)
	fish_changed.emit()


func take_stored_fish(id: int) -> Dictionary:
	for i in fish_storage.size():
		if int(fish_storage[i]["id"]) == id:
			var f: Dictionary = fish_storage[i]
			fish_storage.remove_at(i)
			fish_changed.emit()
			return f
	return {}


## Sell a stored grown fish to the fish market. Returns what it paid (0 if it couldn't).
func sell_to_market(id: int) -> int:
	for f in fish_storage:
		if int(f["id"]) == id:
			var pay := Data.market_buy_price(f)
			if pay <= 0 or f.get("fav", false):
				return 0  # favourites are never sold
			take_stored_fish(id)
			earn(pay, "market_sales")
			return pay
	return 0


## Sell many stored fish to the market in one go (favourites and fish that fetch nothing stay).
## Updates everything once at the end, so selling hundreds of fish doesn't freeze the game.
## Returns [how many sold, what they paid].
func sell_many_to_market(list: Array) -> Array:
	var ids := {}
	for f in list:
		if not f.get("fav", false) and Data.market_buy_price(f) > 0:
			ids[int(f["id"])] = true
	var kept: Array = []
	var n := 0
	var total := 0
	for f in fish_storage:
		if ids.has(int(f["id"])):
			n += 1
			total += Data.market_buy_price(f)
		else:
			kept.append(f)
	if n == 0:
		return [0, 0]
	fish_storage.clear()
	fish_storage.append_array(kept)
	earn(total, "market_sales")
	fish_changed.emit()
	return [n, total]


## Stored grown fish of `max_stars` or fewer (or exactly `max_stars` if `exact`) that can go
## to the market in bulk. Keeps any fish with a show ribbon or marked Keep, and one male and
## one female of each variety (the best).
func market_surplus(max_stars: int, exact: bool = false) -> Array:
	var keep := {}
	var reserved := show_reserved_id()
	var by_best := fish_storage.filter(func(f): return FishData.is_adult(f) and int(f["id"]) != reserved)
	by_best.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]))
	var out: Array = []
	for f in by_best:
		var key := "%s:%s:%s" % [f["species"], f["variety"], f["sex"]]
		if not keep.has(key):
			keep[key] = true
			continue
		var s := int(f["stars"])
		if (s == max_stars if exact else s <= max_stars) and int(f.get("ribbon", 0)) == 0 and not f.get("keep", false) and not f.get("new_find", false) and not f.get("fav", false):
			out.append(f)
	return out


# --- Staff ----------------------------------------------------------------------------

func hire(role: String) -> Dictionary:
	var cap := max_staff()
	if cap >= 0 and staff.size() >= cap:
		notify.emit("Challenge rule: no staff." if cap == 0 else "Challenge rule: at most %d staff. Fire someone first." % cap)
		return {}
	var r: Dictionary = Data.STAFF[role]
	var used := staff.map(func(s): return s["name"])
	var names := Data.STAFF_NAMES.filter(func(n): return not used.has(n))
	if names.is_empty():
		names = Data.STAFF_NAMES
	var person := {"id": _next_staff_id, "role": role, "name": names[randi() % names.size()], "wage": int(r["wage"])}
	if has_perk("first_hire") and not perks_used.has("first_hire"):
		perks_used.append("first_hire")
		person["pay"] = 0.95
		person["wage"] = int(round(person["wage"] * 0.95))
	_next_staff_id += 1
	staff.append(person)
	notify.emit("Hired %s the %s ($%d/month)" % [person["name"], r["name"], person["wage"]])
	staff_changed.emit()
	return person


func fire(id: int) -> void:
	for i in staff.size():
		if int(staff[i]["id"]) == id:
			notify.emit("%s has left the shop" % staff[i]["name"])
			staff.remove_at(i)
			staff_changed.emit()
			return


## A person's level, 1 to 5, from their experience.
static func staff_level(person: Dictionary) -> int:
	var xp := float(person.get("xp", 0.0))
	var lvl := 1
	for i in Data.STAFF_LEVEL_XP.size():
		if xp >= float(Data.STAFF_LEVEL_XP[i]):
			lvl = i + 1
	return lvl


## How long their work takes compared with a trainee (x1.0 at level 1, x0.6 at level 5).
static func staff_work_time(person: Dictionary) -> float:
	return 1.0 - Data.STAFF_LEVEL_SPEED * (staff_level(person) - 1)


## They did a job: some experience, and maybe a new level.
func staff_xp(person: Dictionary, amount: float = 1.0) -> void:
	var before := staff_level(person)
	person["xp"] = float(person.get("xp", 0.0)) + amount
	var now := staff_level(person)
	if now > before:
		notify.emit("⬆ %s the %s is now %s (level %d): %d%% faster at the job." % [person["name"],
			Data.STAFF[person["role"]]["name"], Data.STAFF_LEVEL_NAMES[now - 1], now,
			int(round((1.0 - staff_work_time(person)) * 100.0))])
		staff_changed.emit()


func staff_count(role: String) -> int:
	return staff.filter(func(s): return s["role"] == role).size()


func wage_bill() -> int:
	var w := 0
	for s in staff:
		w += int(s["wage"])
	return w


# --- Expansion ----------------------------------------------------------------------------

func buy_plot(id: String) -> bool:
	if owned_plots.has(id):
		return false
	var p: Dictionary = Data.PLOTS[id]
	if not can_buy_plot(id):
		notify.emit("Buy the %s first" % Data.PLOTS[p["needs"]]["name"])
		return false
	var cost := plot_cost(id)
	if not spend(cost, "expansion"):
		return false
	if has_perk("expansion_25") or has_perk("expansion_10"):
		perks_used.append("expansion")
	owned_plots.append(id)
	notify.emit("Bought the %s! Rent goes up $%d a month." % [p["name"], p["rent"]])
	plots_changed.emit()
	return true


## A plot is for sale once the one it builds on (if any) is owned.
func can_buy_plot(id: String) -> bool:
	var needs: String = Data.PLOTS[id].get("needs", "")
	return not owned_plots.has(id) and (needs == "" or owned_plots.has(needs))


## A plot's price, less a one-time perk discount on your first expansion.
func plot_cost(id: String) -> int:
	var cost := int(round(int(Data.PLOTS[id]["cost"]) * float(rule("plot_price_mult", 1.0))))
	if perks_used.has("expansion"):
		return cost
	var off := 0.0
	if has_perk("expansion_25"):
		off = 0.25
	elif has_perk("expansion_10"):
		off = 0.10
	return int(round(cost * (1.0 - off)))


func rent() -> int:
	var r: int = Data.RENT
	for id in owned_plots:
		r += int(Data.PLOTS[id]["rent"])
	if challenge_state == "active":
		r += int(rule("rent_rise", 0)) * ((abs_day - challenge_start) / DAYS_PER_MONTH)
	return r


# --- Branch shops ------------------------------------------------------------------------

## Wages and rent of every branch, paid at the month end.
func branch_bills() -> int:
	var t := 0
	for b in branches:
		t += Branches.wages(b) + int(Branches.site(b)["rent"])
	return t


func owns_branch(site_id: String) -> bool:
	return branches.any(func(b): return b["site"] == site_id)


func buy_branch(site_id: String) -> bool:
	if owns_branch(site_id):
		return false
	var s: Dictionary = Branches.SITES[site_id]
	if not spend(int(s["cost"]), "expansion"):
		return false
	var b := Branches.new_branch(site_id)
	b["opened"] = abs_day
	branches.append(b)
	notify.emit("Bought the %s! Hire a Cashier there and send it some fish (Branches)." % s["name"])
	branches_changed.emit()
	return true


func branch_hire(i: int, role: String, delta: int) -> void:
	var b: Dictionary = branches[i]
	b["staff"][role] = maxi(0, int(b["staff"][role]) + delta)
	branches_changed.emit()


## Send grown fish to a branch (taken out of wherever they were by the caller).
func branch_receive(i: int, list: Array) -> void:
	var b: Dictionary = branches[i]
	for f in list:
		f.erase("new_find")
		b["fish"].append(f)
	branches_changed.emit()


func branch_call_out(i: int) -> bool:
	var b: Dictionary = branches[i]
	if b["issue"] == "" or b["callout"]:
		return false
	var d: Dictionary = Data.ISSUES[b["issue"]]
	if not spend(int(d["callout"]), "callouts"):
		return false
	b["callout"] = true
	notify.emit("A %s will sort out the %s tomorrow morning." % [String(Data.STAFF[d["fixer"]]["name"]).to_lower(), Branches.site(b)["name"]])
	branches_changed.emit()
	return true


func _branch_day() -> void:
	if branches.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for b in branches:
		var got := Branches.simulate_day(self, b, rng)
		if got > 0:
			earn(got, "branch_sales")
	branches_changed.emit()


# --- Start and loans ---------------------------------------------------------------------

## Unpause a new game at the speed you last played at (normal speed if the rules say so).
func _start_speed() -> void:
	speed = 0
	set_speed(1 if rule("speed_lock", false) else preferred_speed)


## Pick how the shop starts (see Data.STARTS). Unpauses the game.
func choose_start(id: String) -> void:
	start_choice = id
	if has_perk("start_cash"):
		money = int(round(money * 1.05))
	var loan: String = Data.STARTS[id]["loan"]
	if loan != "":
		_add_loan(loan)
	started.emit()
	_start_speed()


func loan_total_owed(id: String) -> int:
	var l: Dictionary = Data.LOANS[id]
	var interest := float(l["interest"]) - (0.01 if has_perk("low_interest") else 0.0)
	return int(round(float(l["amount"]) * (1.0 + maxf(interest, 0.0))))


func loan_monthly(id: String) -> int:
	return int(ceil(float(loan_total_owed(id)) / float(Data.LOANS[id]["months"])))


func _add_loan(id: String) -> void:
	var l: Dictionary = Data.LOANS[id]
	loans.append({"id": _next_loan_id, "name": l["name"], "amount": int(l["amount"]),
		"owed": loan_total_owed(id), "monthly": loan_monthly(id)})
	_next_loan_id += 1
	money += int(l["amount"])
	stats["income"]["loans"] = int(stats["income"].get("loans", 0)) + int(l["amount"])
	money_changed.emit()
	loans_changed.emit()


## Months the bank still wants you to trade before it lends again (0 = it will now).
func months_until_loan() -> int:
	return maxi(0, Data.LOAN_WAIT_MONTHS - history.size())


func can_take_loan() -> bool:
	return extra_loans_taken < Data.EXTRA_LOANS and months_until_loan() == 0


func take_loan(id: String) -> bool:
	if not can_take_loan():
		return false
	extra_loans_taken += 1
	_add_loan(id)
	notify.emit("The bank lent you $%d" % Data.LOANS[id]["amount"])
	return true


func total_debt() -> int:
	var d := 0
	for l in loans:
		d += int(l["owed"])
	return d


## Pay the rest of a loan off now (if you have the money).
func pay_off(loan_id: int) -> bool:
	var lock := int(rule("payoff_lock_days", 0))
	if lock > 0 and abs_day - challenge_start < lock:
		notify.emit("Challenge rule: the bank won't take an early payoff until day %d" % (challenge_start + lock))
		return false
	for l in loans:
		if int(l["id"]) == loan_id:
			if not spend(int(l["owed"]), "loan_repayments"):
				return false
			loans.erase(l)
			totals["loans_paid"] = int(totals["loans_paid"]) + 1
			notify.emit("%s paid off!" % l["name"])
			loans_changed.emit()
			return true
	return false


func _repay_loans() -> void:
	var finished: Array = []
	for l in loans:
		var pay: int = mini(int(l["monthly"]), int(l["owed"]))
		_force_spend(pay, "loan_repayments")
		l["owed"] = int(l["owed"]) - pay
		if int(l["owed"]) <= 0:
			finished.append(l)
	for l in finished:
		loans.erase(l)
		totals["loans_paid"] = int(totals["loans_paid"]) + 1
		notify.emit("%s paid off!" % l["name"])
	loans_changed.emit()


# --- Orders --------------------------------------------------------------------------

func order_supplies(product: String, boxes: int = 1) -> bool:
	var p: Dictionary = Data.PRODUCTS[product]
	var units: int = int(p["box"]) * boxes
	if not spend(int(p["cost"]) * units, "supplies"):
		return false
	pending_orders.append({"product": product, "units": units, "arrives": abs_day + 1})
	notify.emit("Ordered %d x %s, arriving tomorrow" % [units, p["name"]])
	return true


## What the fish market sells of a species: the usual, plus prize varieties you've unlocked.
func market_varieties(species: String) -> Array:
	var out: Array = FishData.MARKET[species].duplicate()
	for unlock in Challenges.PRIZE_VARIETIES:
		var sv: Array = Challenges.PRIZE_VARIETIES[unlock]
		if sv[0] == species and Profile.is_unlocked(unlock):
			out.append(sv[1])
	return out


## What the market charges you for a fish (perks can take a little off).
func fish_order_price(species: String, variety: String, stars: int) -> int:
	var p := Data.wholesale_price(species, variety, stars)
	return int(round(p * 0.95)) if has_perk("import_discount") else p


func order_fish(species: String, variety: String, sex: String, stars: int) -> bool:
	if market_closed():
		notify.emit("Challenge rule: the fish market won't sell to you")
		return false
	if not spend(fish_order_price(species, variety, stars), "fish_orders"):
		return false
	pending_orders.append({"species": species, "variety": variety, "sex": sex, "stars": stars, "units": 1, "arrives": abs_day + 1})
	var f := {"species": species, "variety": variety}
	notify.emit("Ordered a %s %s, arriving tomorrow" % [FishData.full_name(f, Data.SPECIES[species]["name"]), "♂" if sex == "m" else "♀"])
	orders_changed.emit()
	return true


## Each morning: any product with auto-buy on whose stockroom count (plus what's coming)
## is below its level gets enough boxes ordered to reach it, if there's money for them.
func _auto_restock() -> void:
	for id in auto_restock:
		var want := int(auto_restock[id])
		if want <= 0 or not Data.PRODUCTS.has(id):
			continue
		var have := int(stockroom.get(id, 0)) + units_ordered(id)
		if have >= want:
			continue
		var p: Dictionary = Data.PRODUCTS[id]
		var boxes := int(ceil(float(want - have) / float(p["box"])))
		var cost := int(p["cost"]) * int(p["box"]) * boxes
		if not can_afford(cost):
			boxes = int(money / (int(p["cost"]) * int(p["box"])))
			if boxes <= 0:
				notify.emit("Auto-buy: not enough money for %s" % p["name"])
				continue
		order_supplies(id, boxes)


func units_ordered(product: String) -> int:
	var n := 0
	for o in pending_orders:
		if o.get("product", "") == product:
			n += int(o["units"])
	return n


func _deliver_orders() -> void:
	var still: Array = []
	var stock_came := false
	var arrived: Array = []
	for o in pending_orders:
		if int(o["arrives"]) > abs_day:
			still.append(o)
		elif o.has("product"):
			stockroom[o["product"]] = int(stockroom.get(o["product"], 0)) + int(o["units"])
			stock_came = true
		else:
			for i in int(o["units"]):
				arrived.append(new_fish(o["species"], int(o["stars"]), o.get("variety", ""), o.get("sex", "")))
	pending_orders = still
	if stock_came:
		notify.emit("Supplies delivered to the back room")
		stock_changed.emit()
	if not arrived.is_empty():
		if fish_delivered.get_connections().is_empty():
			fish_storage.append_array(arrived)
			notify.emit("Fish delivered to the back room")
		else:
			fish_delivered.emit(arrived)
		fish_changed.emit()


## Fish ordered from the market that haven't arrived yet.
func fish_on_order() -> int:
	var n := 0
	for o in pending_orders:
		if not o.has("product"):
			n += int(o["units"])
	return n


## Take up to `units` of `product` out of the stockroom; returns how many were taken.
func take_stock(product: String, units: int) -> int:
	var have := int(stockroom.get(product, 0))
	var n := mini(have, units)
	if n > 0:
		stockroom[product] = have - n
		stock_changed.emit()
	return n


# --- Month end -----------------------------------------------------------------------

## Monthly cost of a marketing option: the base price, plus half again per expansion owned.
func marketing_cost(id: String) -> int:
	var base: int = int(Data.MARKETING[id]["cost"])
	var plots: int = owned_plots.filter(func(p): return Data.PLOTS.has(p)).size()
	return int(round(base * (1.0 + Data.MARKETING_PER_PLOT * plots)))


func set_marketing(id: String) -> void:
	if id == marketing:
		return
	if id != "" and rule("no_marketing", false):
		notify.emit("Challenge rule: no marketing")
		return
	var cost: int = marketing_cost(id)
	if cost > 0 and not spend(cost, "marketing"):
		return
	marketing = id
	notify.emit("Marketing: " + Data.MARKETING[id]["name"])
	money_changed.emit()


## Showcased tanks are counted by the world and passed in so their upkeep is billed.
var showcase_count := 0
## Monthly running costs of every tank (heating, filters, lights); the world keeps it current.
var tank_upkeep := 0


## Tank running costs this month (a challenge can double them).
func upkeep_bill() -> int:
	return int(round(tank_upkeep * float(rule("upkeep_mult", 1.0))))


func tax_rate() -> float:
	return Data.TAX_RATE * float(rule("tax_mult", 1.0))


## Tax you'd owe on this month's operating profit so far.
func tax_so_far() -> int:
	return int(round(maxi(0, _operating_profit(stats)) * tax_rate()))


## Profit so far this month (borrowed money isn't income).
func month_so_far() -> int:
	var p := 0
	for k in stats.get("income", {}):
		if k != "loans":
			p += int(stats["income"][k])
	for v in stats.get("expenses", {}).values():
		p -= int(v)
	return p


## Bills still to come at the end of this month: rent, wages, loans and running costs.
func bills_due() -> Dictionary:
	var loan := 0
	for l in loans:
		loan += mini(int(l["monthly"]), int(l["owed"]))
	return {"rent": rent(), "wages": wage_bill(), "loans": loan,
		"running costs": upkeep_bill() + Data.SHOWCASE_UPKEEP * showcase_count, "branches": branch_bills()}


func _end_month() -> void:
	# Bills for the month just finished.
	_force_spend(rent(), "rent")
	if not staff.is_empty():
		_force_spend(wage_bill(), "wages")
	if not loans.is_empty():
		_repay_loans()
	if showcase_count > 0:
		_force_spend(Data.SHOWCASE_UPKEEP * showcase_count, "showcase")
	if tank_upkeep > 0:
		_force_spend(upkeep_bill(), "tank_upkeep")
	if not branches.is_empty():
		_force_spend(branch_bills(), "branch_costs")
		for b in branches:
			b["last_month"] = b["month"]
			b["month"] = {"income": 0, "customers": 0}
	# Tax on the month's operating profit, once everything else is paid.
	var taxable := _operating_profit(stats)
	if taxable > 0:
		_force_spend(int(round(taxable * tax_rate())), "tax")
	_pay_rises()
	var report := stats.duplicate(true)
	report["title"] = "%s, Year %d" % [MONTHS[month], year]
	report["balance"] = money
	report["debt"] = total_debt()
	report["reputation"] = reputation
	var income := 0
	for k in report["income"]:
		if k != "loans":  # borrowed money isn't profit
			income += int(report["income"][k])
	var expenses := 0
	for v in report["expenses"].values():
		expenses += int(v)
	report["total_income"] = income
	report["total_expenses"] = expenses
	report["profit"] = income - expenses
	var op := _operating_profit(report)
	report["operating_profit"] = op
	totals["profit"] = int(totals["profit"]) + op
	if int(report.get("unhappy", 0)) <= PERFECT_ALLOWANCE and int(report.get("customers", 0)) >= PERFECT_CUSTOMERS:
		totals["perfect_months"] = int(totals.get("perfect_months", 0)) + 1
	if challenge_state == "active":
		var fails: Array = challenge_def().get("fail", [])
		var trading := op - int(report["income"].get("show_prizes", 0)) - int(report["income"].get("goal_rewards", 0))
		if fails.has("month_loss") and trading < 0:
			challenge_fail = "month_loss"
		elif fails.has("broke_month") and money < 0:
			challenge_fail = "broke_month"
	last_report = report
	history.append(report)
	day = 1
	month += 1
	if month >= MONTHS.size():
		month = 0
		year += 1
	_reset_stats()
	# Next month's marketing is paid up front.
	if marketing != "":
		var cost: int = marketing_cost(marketing)
		if money >= cost:
			_force_spend(cost, "marketing")
		else:
			marketing = ""
			notify.emit("Marketing stopped: not enough money")
	month_ended.emit(report)
	autosave_wanted.emit()


## Operating profit (taxed, and used for goals): income less running costs. Leaves out
## borrowing, refunds, building, expansion and loan repayments.
static func _operating_profit(s: Dictionary) -> int:
	var op := 0
	for k in s["income"]:
		if k != "loans" and k != "refunds":
			op += int(s["income"][k])
	for k in s["expenses"]:
		if not ["construction", "expansion", "loan_repayments"].has(k):
			op -= int(s["expenses"][k])
	return op


## Staff get a little more every month they stay (experience), up to a cap.
func _pay_rises() -> void:
	for s in staff:
		var base: float = float(Data.STAFF[s["role"]]["wage"]) * float(s.get("pay", 1.0))
		s["months"] = int(s.get("months", 0)) + 1
		s["wage"] = mini(int(round(base * (1.0 + Data.STAFF_RAISE * int(s["months"])))), int(round(base * Data.STAFF_RAISE_CAP)))
	staff_changed.emit()


## Bills that must be paid even if it takes you into debt.
func _force_spend(amount: int, category: String) -> void:
	money -= amount
	stats["expenses"][category] = int(stats["expenses"].get(category, 0)) + amount
	money_changed.emit()


func _reset_stats() -> void:
	stats = {
		"income": {}, "expenses": {},
		"customers": 0, "happy": 0, "unhappy": 0, "gave_up": 0, "tanks_cleaned": 0, "fish_sold": 0, "items_sold": 0, "fish_bred": 0,
	}



# --- Fish shows -------------------------------------------------------------------------
## A show every SHOW_EVERY days; every 4th is a Grand Show. Enter one adult fish that fits
## the show's class. You compete against five rival breeders who get better as the shows
## go on. Prizes: money for the top three; a win brings a prize fish 60% of the time (always at a Grand Show), and winning a
## Grand Show unlocks the next locked variety of the species you entered (or the next one
## of any species if that one has none left), and gives you a pair of it.

const SHOW_EVERY := 14
const SHOW_CLASSES := {
	"open": {"name": "Open Class", "desc": "Any adult fish"},
	"quality": {"name": "Quality Class", "desc": "3★ or better"},
	"rare": {"name": "Rare Varieties", "desc": "Bred varieties and mutations only"},
	"guppy": {"name": "Guppy Class", "desc": "Guppies only"},
	"goldfish": {"name": "Goldfish Class", "desc": "Goldfish only"},
	"betta": {"name": "Betta Class", "desc": "Bettas only"},
	"neon": {"name": "Tetra Class", "desc": "Tetras only"},
	"angelfish": {"name": "Angelfish Class", "desc": "Angelfish only"},
}
## 9 long (Open twice) so the Grand Show (every 4th) lands on every class in turn.
const SHOW_ORDER := ["open", "guppy", "quality", "betta", "goldfish", "open", "neon", "rare", "angelfish"]
const SHOW_PRIZES := [500, 250, 100]


## A heads-up a week, three days and one day before each show.
func _show_reminder() -> void:
	var left := next_show_day() - abs_day
	if not left in [7, 3, 1]:
		return
	var when := "tomorrow" if left == 1 else "in %d days" % left
	var what := "you've entered %s" % FishData.full_name(show_entry, Data.SPECIES[show_entry["species"]]["name"]) 		if not show_entry.is_empty() else "no fish entered yet"
	notify.emit("%s %s (%s): %s" % [show_title(), when, SHOW_CLASSES[show_class()]["desc"], what])


func next_show_day() -> int:
	return show_number * SHOW_EVERY


func show_class(n: int = -1) -> String:
	if n < 0:
		n = show_number
	if only_species() != "":
		return only_species()  # Mono-Species: every show is for your species
	return SHOW_ORDER[(n - 1) % SHOW_ORDER.size()]


func is_grand(n: int = -1) -> bool:
	if n < 0:
		n = show_number
	return n % 4 == 0


func show_title(n: int = -1) -> String:
	if n < 0:
		n = show_number
	return ("Grand Show: " if is_grand(n) else "") + SHOW_CLASSES[show_class(n)]["name"]


func can_enter(f: Dictionary, cls: String = "") -> bool:
	if cls == "":
		cls = show_class()
	if not FishData.is_adult(f):
		return false
	match cls:
		"quality":
			return int(f["stars"]) >= 3
		"rare":
			return FishData.variety(f["species"], f["variety"])["kind"] != "common"
		"guppy", "goldfish", "betta", "neon", "angelfish":
			return f["species"] == cls
	return true


## Your best fish in storage for a show class ({} if none). While nothing is entered it's
## kept back from auto-stock and branch deliveries, so it's still there on show day.
func show_pick(cls: String = "") -> Dictionary:
	var best: Dictionary = {}
	for f in fish_storage:
		if can_enter(f, cls) and (best.is_empty() or show_score(f) > show_score(best)):
			best = f
	return best


## The id of the fish being kept for the next show, or -1.
func show_reserved_id() -> int:
	if not show_entry.is_empty() or not auto_enter_shows:
		return -1
	var f := show_pick()
	return int(f["id"]) if not f.is_empty() else -1


## Each rival's luck on the day: up to this much above or below their strength.
const RIVAL_LUCK := 15.0


## How good the rival breeders are at show `n` (before each one's luck, +/-15). They improve
## every show but top out where your best fish (5 stars, a rare variety) can still win a Grand
## Show: slowly at first (+1.5 a show for the first six), then +2.5.
func rival_strength(n: int = -1) -> float:
	if n < 0:
		n = show_number
	return minf(98.0, 60.0 + 1.5 * mini(n - 1, 5) + 2.5 * maxi(n - 6, 0)) + (6.0 if is_grand(n) else 0.0) \
		+ float(rule("rival_bonus", 0))


## The lowest and highest score a rival can get at show `n` (the next one by default), rounded
## the way the judges do.
func rival_range(n: int = -1) -> Array[int]:
	var s := rival_strength(n)
	return [int(roundf(s - RIVAL_LUCK)), int(roundf(s + RIVAL_LUCK))]


## A show score in two whole parts that always add up to the score shown: [quality, rarity
## bonus, score]. Quality matches the fish's details; any rounding goes in the bonus.
func score_parts(f: Dictionary) -> Array[int]:
	var total := int(roundf(show_score(f)))
	var q := int(roundf(Genetics.quality(f)))
	return [q, total - q, total]


func show_score(f: Dictionary) -> float:
	var v := FishData.variety(f["species"], f["variety"])
	return Genetics.quality(f) + float(v["mult"]) * 9.0


## Enter a fish in the next show; the previous entry goes back. `from_tank` is the number of
## the tank it was taken from (0 = storage): it goes back there after the show.
func enter_show(f: Dictionary, from_tank: int = 0) -> void:
	withdraw_show()
	if from_tank > 0:
		f["show_home"] = from_tank
		f["show_keep_was"] = f.get("keep", null)
	show_entry = f
	notify.emit("Entered in the %s on day %d" % [show_title(), next_show_day()])
	fish_changed.emit()


func withdraw_show() -> void:
	if not show_entry.is_empty():
		var f := show_entry
		show_entry = {}
		_send_home(f, false)
		fish_changed.emit()


func _run_show() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var n := show_number
	show_number += 1
	var grand := is_grand(n)
	var result := {"title": show_title(n), "grand": grand, "placings": [], "prize": "", "place": 0}
	if show_entry.is_empty() and auto_enter_shows:
		var pick := show_pick(show_class(n))
		var from: Node = null
		# Show Tank fish are there for shows: the best of them goes if it beats storage's best.
		if show_tanks_probe.is_valid():
			for t in show_tanks_probe.call():
				for f in t.fish:
					if can_enter(f, show_class(n)) and (pick.is_empty() or show_score(f) > show_score(pick)):
						pick = f
						from = t
		if not pick.is_empty():
			if from == null:
				show_entry = take_stored_fish(int(pick["id"]))
			else:
				show_entry = from.remove_fish(int(pick["id"]))
				show_entry["show_home"] = from.number
				show_entry["show_keep_was"] = show_entry.get("keep", null)
			notify.emit("Auto-entered %s in the %s" % [fish_label(show_entry), show_title(n)])
	if show_entry.is_empty():
		notify.emit("The %s went ahead without you" % show_title(n))
		return
	# Rivals improve every show but top out where your best fish (5 stars, a rare variety)
	# can still win a Grand Show.
	# Slow at first (+1.5 a show for the first six), then +2.5.
	var strength := rival_strength(n)
	var entries: Array = []
	var rivals := ["Mabel's Guppies", "Aqua Bros", "Finley Farms", "The Koi Club", "Reef & Co"]
	for r in rivals:
		entries.append({"name": r, "score": roundf(strength + rng.randf_range(-RIVAL_LUCK, RIVAL_LUCK)), "you": false})
	# Your fish scores exactly what the show panel says; you win any tie.
	var mine := show_entry
	entries.append({"name": "You: " + fish_label(mine), "score": roundf(show_score(mine)), "you": true})
	entries.sort_custom(func(a, b): return a["score"] > b["score"] or (a["score"] == b["score"] and a["you"]))
	var place := 0
	for i in entries.size():
		if entries[i]["you"]:
			place = i + 1
	result["placings"] = entries
	result["place"] = place
	result["fish_id"] = int(mine["id"])
	var prizes: Array[String] = []
	if place <= 3:
		var cash: int = int(round(SHOW_PRIZES[place - 1] * (3 if grand else 1) * (1.1 if has_perk("show_prizes") else 1.0)))
		earn(cash, "show_prizes")
		prizes.append("$%d" % cash)
		change_reputation([6.0, 3.0, 1.5][place - 1] * (2.0 if grand else 1.0))
		mine["ribbon"] = int(mine.get("ribbon", 0)) + 1
		awards.append({"title": show_title(n), "place": place, "grand": grand, "day": abs_day, "species": mine["species"],
			"fish": FishData.full_name(mine, Data.SPECIES[mine["species"]]["name"])})
		prizes.append("a %s trophy" % ["gold", "silver", "bronze"][place - 1])
	if place == 1:
		totals["shows_won"] = int(totals["shows_won"]) + 1
		if FishData.commons(mine["species"]).has(mine["variety"]):
			totals["underdog_wins"] = int(totals.get("underdog_wins", 0)) + 1
		if grand:
			totals["grand_won"] = int(totals["grand_won"]) + 1
			var next := _next_locked(mine["species"])
			if not next.is_empty():
				unlocked.append(next[0] + ":" + next[1])
				if not book_won.has(next[0] + ":" + next[1]):
					book_won.append(next[0] + ":" + next[1])
				for sex in ["m", "f"]:
					var u := new_fish(next[0], 3, next[1], sex)
					u["keep"] = true  # a newly unlocked pair is never auto-stocked and sold
					u["origin"] = "grand"
					fish_storage.append(u)
				prizes.append("unlocked %s (a pair is in storage)" % FishData.full_name({"species": next[0], "variety": next[1]}, Data.SPECIES[next[0]]["name"]))
		if rng.randf() < 0.6 or grand:
			var gift := _prize_fish(rng, mine["species"])
			gift["keep"] = true
			gift["origin"] = "prize"
			fish_storage.append(gift)
			var gk: String = gift["species"] + ":" + gift["variety"]
			if not book_won.has(gk) and not discovered.has(gk):
				book_won.append(gk)
			prizes.append("a prize fish (in storage): " + fish_label(gift))
		else:
			prizes.append("no prize fish this time")
	result["prize"] = ", ".join(prizes) if not prizes.is_empty() else "nothing this time"
	# The entry comes home: back to the tank it came from, else storage kept off sale (placed
	# or not) so auto-stock doesn't put it out for a customer to buy.
	var home := _send_home(mine, true)
	result["home"] = home
	add_log("fish", "%s came home from the %s (%s)" % [fish_label(mine), show_title(n), home])
	show_entry = {}
	last_show = result
	fish_changed.emit()
	if place <= 3:
		awards_changed.emit()
	show_result.emit(result)


## Put a show entry back where it came from: its tank if it still has room, else storage,
## kept off sale. Returns where it went ("Star Breeding Tank #3" or "storage").
func _send_home(f: Dictionary, after_show: bool) -> String:
	var num := int(f.get("show_home", 0))
	var was: Variant = f.get("show_keep_was", null)
	f.erase("show_home")
	f.erase("show_keep_was")
	f["keep"] = true
	if num > 0 and show_home_probe.is_valid():
		var where: String = show_home_probe.call(f, num, was)
		if where != "":
			fish_changed.emit()
			return where
		if after_show:
			notify.emit("%s's tank (#%d) is full or gone, so it's in storage" % [fish_label(f), num])
	fish_storage.append(f)
	fish_changed.emit()
	return "storage"


## The next locked variety of this species, else the next locked one of any species.
func _next_locked(species: String = "") -> Array:
	for l in FishData.LOCKED:
		if l[0] == species and not unlocked.has(l[0] + ":" + l[1]):
			return l
	for l in FishData.LOCKED:
		if not unlocked.has(l[0] + ":" + l[1]):
			return l
	return []


## A good fish of a bred (second generation or later, unlocked) variety: half the time of the
## species you entered, otherwise of any species.
func _prize_fish(rng: RandomNumberGenerator, entered: String = "") -> Dictionary:
	var species: Array = FishData.VARIETIES.keys()
	if FishData.VARIETIES.has(entered) and rng.randf() < 0.5:
		species = [entered]
	var pool: Array = []
	for sp in species:
		for v in FishData.VARIETIES[sp]:
			var d: Dictionary = FishData.VARIETIES[sp][v]
			if d["kind"] == "recipe" and int(d.get("gen", 1)) >= 2 and Genetics.is_unlocked(sp, v, unlocked):
				pool.append([sp, v])
	var pick: Array = pool[rng.randi() % pool.size()]
	return new_fish(pick[0], rng.randi_range(3, 4), pick[1])


func fish_label(f: Dictionary) -> String:
	return Data.fish_label(f)


# --- Goals and achievements -----------------------------------------------------------------

## The world reports these (they live in the scene).
var showcase_peak := 0
## Ids of the "First steps" checklist done so far (see hud.gd FIRST_STEPS).
var first_steps: Array = []


func stat_value(key: String) -> float:
	match key:
		"varieties":
			return discovered.size()
		"plots":
			return owned_plots.size()
		"wings":
			return owned_plots.filter(func(p): return p != "hall").size()
		"staff":
			return staff.size()
		"showcases":
			return maxi(showcase_count, showcase_peak)
		"reputation":
			return reputation
		"money":
			return money
		"cash_clear":
			return money - total_debt()
		"debt_free":
			return 1.0 if loans.is_empty() and int(totals.get("loans_paid", 0)) > 0 else 0.0
		"showcases_now":
			return showcase_count
		"goal_stars":
			return stars_earned
		"best_month":
			var best := -999999  # no month finished yet: see has_best_month
			for r in history.slice(_challenge_month0()):
				best = maxi(best, int(r.get("operating_profit", 0)))
			return best
		"kinds_for_sale":
			return float(kinds_probe.call()) if kinds_probe.is_valid() else 0.0
	return float(totals.get(key, 0))


## Whether a month has finished, so "best_month" is a real figure (never show it before then).
func has_best_month() -> bool:
	return not history.slice(_challenge_month0()).is_empty()


## Index into history of the first month report of this challenge (all of it in free play).
func _challenge_month0() -> int:
	if challenge == "":
		return 0
	return maxi(0, history.size() - (abs_day - challenge_start) / DAYS_PER_MONTH)


func check_goals() -> void:
	showcase_peak = maxi(showcase_peak, showcase_count)
	for a in Goals.ACHIEVEMENTS:
		if not achievements_done.has(a[0]) and stat_value(a[3]) >= float(a[4]):
			achievements_done.append(a[0])
			notify.emit("♛ Achievement: %s (%s)" % [a[1], a[2]])
			goals_changed.emit()
	while stars_earned < Goals.STARS.size():
		var star: Dictionary = Goals.STARS[stars_earned]
		for g in star["goals"]:
			if stat_value(g[0]) < float(g[1]):
				return
		stars_earned += 1
		earn(int(star["reward"]), "goal_rewards")
		notify.emit("★ %s! Reward: $%d" % [star["name"], star["reward"]])
		goals_changed.emit()


# --- Challenges --------------------------------------------------------------------------

## The challenge being played, or {} in free play.
func challenge_def() -> Dictionary:
	return Challenges.LIST.get(challenge, {})


## A rule of the challenge being played (see Challenges.LIST "rules"), or `default`.
func rule(key: String, default: Variant = null) -> Variant:
	if challenge_state != "active":
		return default
	return challenge_def().get("rules", {}).get(key, default)


## Staff limit from the challenge (-1 = no limit).
func max_staff() -> int:
	return int(rule("max_staff", -1))


func market_closed() -> bool:
	return rule("no_market", false)


## A perk in play: picked for this game, or an always-on one you've unlocked.
func has_perk(id: String) -> bool:
	if perks.has(id):
		return true
	var p: Dictionary = Challenges.PERKS.get(id, {})
	return not p.is_empty() and not p["pick"] and Profile.has_perk(id)


## Pick this game's perks (free play only, before the start). Keeps at most MAX_PERKS.
func set_perks(list: Array) -> void:
	perks = list.slice(0, Challenges.MAX_PERKS)
	Genetics.recipe_bonus = 0.02 if has_perk("lucky") else 0.0


func choose_challenge(id: String) -> void:
	var c: Dictionary = Challenges.LIST[id]
	set_perks([])
	challenge = id
	challenge_start = abs_day
	challenge_state = "active"
	challenge_fail = ""
	start_choice = "challenge"
	var r: Dictionary = c.get("rules", {})
	challenge_species = ""
	if String(r.get("only_species", "")) == "random":
		var keys: Array = Data.SPECIES.keys()
		challenge_species = keys[randi() % keys.size()]
	elif r.has("only_species"):
		challenge_species = r["only_species"]
	money = int(r.get("start_money", Data.START_MONEY))
	if r.has("loan"):
		_add_loan(r["loan"])
	if r.has("start_rep"):
		reputation = float(r["start_rep"])
		_rep_at_dawn = reputation
	# The starting shop comes with staff; let go of any the rules don't allow.
	var cap := max_staff()
	while cap >= 0 and staff.size() > cap:
		staff.pop_back()
	staff_changed.emit()
	money_changed.emit()
	var pick := ("Your species: %s. " % species_plural(challenge_species)) if challenge_species != "" else ""
	notify.emit("Challenge: %s. %s %sTime limit: %s." % [c["name"], c["desc"], pick, Challenges.days_text(int(c["days"]))])
	started.emit()
	_start_speed()


func challenge_deadline() -> int:
	return challenge_start + int(challenge_def().get("days", 0))


func challenge_days_left() -> int:
	return maxi(0, challenge_deadline() - abs_day)


## After a challenge ends (won or lost): carry on this shop in free play, with the normal
## goals and no challenge on screen. The win (and its unlock) is already in the profile.
func leave_challenge() -> void:
	if challenge == "":
		return
	add_log("notice", "Left the %s challenge for free play" % challenge_def().get("name", challenge))
	challenge = ""
	challenge_state = ""
	challenge_fail = ""
	goals_changed.emit()
	fish_changed.emit()


## Every challenge goal met right now?
func challenge_met() -> bool:
	for g in challenge_def().get("goals", []):
		if stat_value(g[0]) < float(g[1]):
			return false
	return true


## The world tells us a tank with fish in it got dirty (for Clean Machine).
func note_dirty_tank() -> void:
	if challenge_state == "active" and challenge_def().get("fail", []).has("dirty"):
		challenge_fail = "dirty"


## Picked customers buy only this species ("" = any): Mono-Species.
func only_species() -> String:
	var r := String(rule("only_species", ""))
	if r == "":
		return ""
	if challenge_species != "":
		return challenge_species
	return "guppy" if r == "random" else r  # a save from before the species was random


## "Guppies", "Goldfish", "Tetras"... (the species shows' own wording).
func species_plural(sp: String) -> String:
	return String(SHOW_CLASSES.get(sp, {}).get("desc", sp + "s")).trim_suffix(" only")


func _check_challenge() -> void:
	if challenge_state != "active":
		return
	var c := challenge_def()
	var fails: Array = c.get("fail", [])
	if challenge_fail == "":
		if fails.has("broke") and money < 0:
			challenge_fail = "broke"
		elif fails.has("rep_60") and reputation < 60.0 and abs_day - challenge_start >= int(c.get("grace", 10)):
			challenge_fail = "rep_60"
	if challenge_fail != "":
		challenge_state = "failed"
		notify.emit("Challenge lost: %s. (%s)" % [c["name"], Challenges.fail_text(challenge_fail, c)])
		challenge_over.emit(false)
		return
	var survive: bool = c.get("survive", false)
	var at_end := abs_day >= challenge_deadline()
	if challenge_met() and (not survive or at_end):
		challenge_state = "won"
		var first := Profile.record_win(challenge, abs_day - challenge_start)
		notify.emit("♛ Challenge complete: %s! %s" % [c["name"],
			("Unlocked: %s." % Challenges.reward_text(c)) if first else "Your best time is saved."])
		challenge_over.emit(true)
	elif at_end:
		challenge_state = "failed"
		notify.emit("Out of time: the %s challenge is over." % c["name"])
		challenge_over.emit(false)


