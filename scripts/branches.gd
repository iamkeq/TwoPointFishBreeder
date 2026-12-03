extends RefCounted
## Branch shops: more shops across town that you don't run yourself. You buy one, hire
## people to work there and send it fish (from your own breeding); the staff do the rest
## and tell you what they need. Each day is worked out in numbers, not walked around:
##   customers come in (more with good reputation and plenty of fish), Cashiers serve them
##   (CUSTOMERS_PER_CASHIER each), fish buyers look for the species they want, supply
##   buyers need a Stocker to have filled the shelves, Fish Keepers keep the tanks clean,
##   and the same problems as at home (sick fish, bad water, cracked tanks) need a Vet or
##   Handyman, or a paid call-out.
## Takings go straight into your money; wages and rent are paid at the month end.
## A branch is a Dictionary kept in Game.branches (see new_branch).

const Data := preload("res://scripts/data.gd")
const FishData := preload("res://scripts/fish_data.gd")

const SITES := {
	"corner": {"name": "Corner Shop", "cost": 12000, "rent": 300, "traffic": 30,
		"desc": "A little shop on a quiet corner across town."},
	"high_street": {"name": "High Street Shop", "cost": 25000, "rent": 550, "traffic": 55,
		"desc": "A busy spot on the high street."},
	"mall": {"name": "Mall Unit", "cost": 45000, "rent": 900, "traffic": 90,
		"desc": "A big unit in the shopping centre: crowds every day."},
}
const CUSTOMERS_PER_CASHIER := 30
## Branch fish sell for a bit more (town-centre prices).
const MARKUP := 1.1
const SUPPLY_PRICE := 11
const SUPPLY_COST := 5
## A Stocker orders this many supplies when the branch drops below SUPPLY_LOW.
const SUPPLY_ORDER := 60
const SUPPLY_LOW := 30
const MAX_FISH := 60
## Which staff a branch can have (all the home roles).
const ROLES := ["cashier", "stocker", "keeper", "vet", "handyman"]
## What shoppers ask for, roughly (guppies are the most popular).
const WANTS := {"guppy": 4.0, "goldfish": 3.0, "betta": 2.0, "neon": 2.0, "angelfish": 1.5}


static func new_branch(site: String) -> Dictionary:
	var staff := {}
	for r in ROLES:
		staff[r] = 0
	return {"site": site, "staff": staff, "fish": [], "supplies": 0, "rep": 50.0, "dirt": 0.0,
		"issue": "", "issue_days": 0, "callout": false, "requests": [],
		"yday": {}, "month": {"income": 0, "customers": 0}, "opened": 0}


static func site(b: Dictionary) -> Dictionary:
	return SITES[b["site"]]


static func wages(b: Dictionary) -> int:
	var w := 0
	for r in b["staff"]:
		w += int(b["staff"][r]) * int(Data.STAFF[r]["wage"])
	return w


static func staff_total(b: Dictionary) -> int:
	var n := 0
	for r in b["staff"]:
		n += int(b["staff"][r])
	return n


## One day at a branch. Returns the money taken (already added to the books by the caller).
static func simulate_day(game: Node, b: Dictionary, rng: RandomNumberGenerator) -> int:
	var st: Dictionary = b["staff"]
	var name: String = site(b)["name"]
	var fish: Array = b["fish"]
	# A call-out from yesterday fixes the problem first thing.
	if b["callout"]:
		_fix(game, b)
	elif b["issue"] != "" and int(st.get(Data.ISSUES[b["issue"]]["fixer"], 0)) > 0 and int(b["issue_days"]) >= 1:
		_fix(game, b)
	# Customers.
	var kinds := {}
	for f in fish:
		kinds[f["species"]] = true
	var traffic := float(site(b)["traffic"]) * (0.5 + float(b["rep"]) / 100.0) * (0.8 + 0.08 * kinds.size())
	if game.blackout:
		traffic = 0.0
	var customers := int(round(traffic * rng.randf_range(0.85, 1.15)))
	var served := mini(customers, int(st["cashier"]) * CUSTOMERS_PER_CASHIER)
	var queue_lost := customers - served
	var income := 0
	var sold_fish := 0
	var sold_items := 0
	var lost := queue_lost
	var wanted := {}
	var sick: bool = b["issue"] == "sick"
	for i in served:
		var happy := false
		if rng.randf() < 0.6:  # here for fish
			var want := _pick_want(rng)
			var pool := fish.filter(func(f): return f["species"] == want)
			if pool.is_empty() and rng.randf() < 0.4:
				pool = fish
			if not pool.is_empty() and not sick and rng.randf() < 0.8:
				var f: Dictionary = pool[rng.randi() % pool.size()]
				fish.erase(f)
				income += int(round(Data.fish_price(f) * MARKUP))
				sold_fish += 1
				game.add_stat("fish_sold")
				game.add_stat("sold_" + String(f["species"]))
				happy = true
			else:
				wanted[want] = int(wanted.get(want, 0)) + 1
		if rng.randf() < 0.45:  # and/or supplies
			if int(st["stocker"]) > 0 and int(b["supplies"]) > 0:
				var n := mini(rng.randi_range(1, 2), int(b["supplies"]))
				b["supplies"] = int(b["supplies"]) - n
				income += n * SUPPLY_PRICE
				sold_items += n
				game.add_stat("items_sold", n)
				happy = true
		if not happy:
			lost += 1
	# Reputation follows how many leave happy, less for dirty tanks and problems.
	var share := 1.0 - float(lost) / maxf(1.0, float(customers))
	var target := share * 100.0
	if float(b["dirt"]) > 50.0:
		target -= 15.0
	if b["issue"] != "":
		target -= 10.0
	b["rep"] = clampf(float(b["rep"]) + (target - float(b["rep"])) * 0.05, 0.0, 100.0)
	# Tanks get dirty; Fish Keepers clean.
	b["dirt"] = clampf(float(b["dirt"]) + 3.0 + fish.size() * 0.08 - int(st["keeper"]) * 12.0, 0.0, 100.0)
	if b["issue"] == "bad_water":
		b["dirt"] = minf(100.0, float(b["dirt"]) + 6.0)
	# Problems.
	if b["issue"] == "":
		if not fish.is_empty() and game.abs_day - int(b["opened"]) >= 7:
			for id in Data.ISSUES:
				var ch := float(Data.ISSUES[id]["chance"]) * 4.0  # a whole shop of tanks
				if id == "sick":
					ch += float(b["dirt"]) / 100.0 * 0.04
				if rng.randf() < ch:
					b["issue"] = id
					b["issue_days"] = 0
					var d: Dictionary = Data.ISSUES[id]
					game.notify.emit("%s %s: %s!" % [d["icon"], name, String(d["name"]).to_lower()])
					break
	else:
		b["issue_days"] = int(b["issue_days"]) + 1
		var deaths := float(Data.ISSUES[b["issue"]]["deaths"])
		if not fish.is_empty() and rng.randf() < deaths * 3.0:
			fish.remove_at(rng.randi() % fish.size())
			game.add_stat("fish_died")
	# Fish grow old there too: drop any past their time.
	for f in fish.duplicate():
		f["age"] = int(f.get("age", 0)) + 1
		if FishData.days_left(f) <= 0:
			fish.erase(f)
	# A Stocker orders supplies when they run low.
	if int(st["stocker"]) > 0 and int(b["supplies"]) < SUPPLY_LOW:
		var cost := SUPPLY_ORDER * SUPPLY_COST
		if game.money >= cost:
			game.spend(cost, "branch_supplies")
			b["supplies"] = int(b["supplies"]) + SUPPLY_ORDER
	b["yday"] = {"customers": customers, "fish": sold_fish, "items": sold_items, "income": income, "lost": lost,
		"queue": queue_lost, "wanted": wanted}
	b["month"]["income"] = int(b["month"].get("income", 0)) + income
	b["month"]["customers"] = int(b["month"].get("customers", 0)) + customers
	_requests(game, b, wanted, queue_lost, served)
	return income


## "guppies", "goldfish", "bettas".
static func plural(species: String) -> String:
	var n := String(Data.SPECIES[species]["name"]).to_lower()
	if n.ends_with("fish"):
		return n
	if n.ends_with("y"):
		return n.left(-1) + "ies"
	return n + "s"


static func _pick_want(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for s in WANTS:
		total += float(WANTS[s])
	var r := rng.randf() * total
	for s in WANTS:
		r -= float(WANTS[s])
		if r <= 0.0:
			return s
	return "guppy"


static func _fix(game: Node, b: Dictionary) -> void:
	if b["issue"] == "":
		b["callout"] = false
		return
	var d: Dictionary = Data.ISSUES[b["issue"]]
	game.notify.emit("✔ %s: %s sorted." % [site(b)["name"], String(d["name"]).to_lower()])
	game.add_stat("issues_fixed")
	if b["issue"] == "bad_water":
		b["dirt"] = minf(float(b["dirt"]), 30.0)
	b["issue"] = ""
	b["issue_days"] = 0
	b["callout"] = false


## What the staff are asking for. New requests are passed on as a notice.
static func _requests(game: Node, b: Dictionary, wanted: Dictionary, queue_lost: int, served: int) -> void:
	var st: Dictionary = b["staff"]
	var out: Array = []
	if int(st["cashier"]) == 0:
		out.append(["cashier", "We need a Cashier: nobody can pay!"])
	elif queue_lost > served / 5:
		out.append(["cashier+", "The queues are too long: please hire another Cashier."])
	if b["fish"].size() < 6:
		var keys := wanted.keys()
		keys.sort_custom(func(x, y): return wanted[x] > wanted[y])
		var ask := ", ".join(PackedStringArray(keys.slice(0, 2).map(func(k): return plural(k))))
		out.append(["fish", "We're nearly out of fish: send some over%s." % (" (people want %s)" % ask if ask != "" else "")])
	elif not wanted.is_empty():
		var top: String = wanted.keys().reduce(func(a, k): return k if a == null or wanted[k] > wanted[a] else a, null)
		if int(wanted[top]) >= 3:
			out.append(["want_" + top, "Customers keep asking for %s: send some if you can." % plural(top)])
	if int(st["stocker"]) == 0:
		out.append(["stocker", "Hire a Stocker to fill the supply shelves (they order supplies too)."])
	if float(b["dirt"]) > 50.0 and int(st["keeper"]) == 0:
		out.append(["keeper", "The tanks are filthy: we need a Fish Keeper."])
	if b["issue"] != "" and not b["callout"]:
		var d: Dictionary = Data.ISSUES[b["issue"]]
		if int(st.get(d["fixer"], 0)) == 0:
			out.append([d["fixer"], "%s: we need a %s (or call one out)." % [d["name"], Data.STAFF[d["fixer"]]["name"]]])
	var before: Array = b["requests"].map(func(r): return r[0])
	for r in out:
		if not before.has(r[0]):
			game.notify.emit("✉ %s: \"%s\"" % [site(b)["name"], r[1]])
			break  # one at a time is plenty
	b["requests"] = out
