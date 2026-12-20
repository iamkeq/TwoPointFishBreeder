extends RefCounted
## Challenge games: a fresh shop with a goal, a time limit and sometimes a twist in the
## rules. On the start screen you're dealt three challenges (ones you haven't beaten first)
## and pick one. Beating a challenge unlocks its reward for every game from then on (see
## profile.gd): a prize item to build (Build > Prizes), a perk (a small boost you can pick
## for a free-play game, at most MAX_PERKS at once), or both. The hardest challenges give
## the best-looking prizes rather than the biggest boosts.
##
## Each challenge:
##   name, desc, days (time limit), unlock (item id, optional), perk (perk id, optional)
##   stars    difficulty, 1 (easy) to 5 (very hard)
##   goals    [[stat, target, text], ...] read from Game.stat_value. Without "survive" you
##            win the moment they're all met; with it, at the deadline.
##   survive  true: win by lasting until the deadline (and meeting any goals by then)
##   fail     ways to lose early: "broke" (money below $0 at any time), "broke_month"
##            (below $0 at a month end), "month_loss" (a month with an operating loss, not counting show prizes or goal rewards),
##            "rep_60" (reputation under 60% after the first "grace" days, default 10), "dirty" (a tank with
##            fish gets dirty: 50% or more), "wrong_species" (selling anything else)
##   rules    twists, see RULE_TEXT: start_money, loan, max_staff, no_market, no_marketing,
##            tax_mult, rent_rise, fish_price_mult, only_species, traffic_mult, picky,
##            start_rep, owner_till, upkeep_mult, blackouts, speed_lock

const Data := preload("res://scripts/data.gd")

const MAX_PERKS := 3

const LIST := {
	# --- Money and economy ---
	"shoestring": {"stars": 2, "name": "Shoestring Start", "days": 90, "survive": true, "fail": ["broke"],
		"rules": {"start_money": 1500}, "perk": "start_cash", "unlock": "gold_rug",
		"desc": "Begin with no loan and $1,500, never drop below $0, and grow it to $5,000 in 3 months.",
		"goals": [["money", 5000, "Have $5,000 in the bank"]]},
	"debt_free": {"stars": 1, "name": "Debt Free", "days": 180, "rules": {"loan": "large", "start_money": 0, "payoff_lock_days": 60}, "perk": "low_interest", "unlock": "pedestal_coin",
		"desc": "Start on the large loan with no savings of your own, then pay it all off within 6 months. The bank won't take an early payoff for the first 2 months.",
		"goals": [["debt_free", 1, "Pay off every loan"]]},
	"no_marketing": {"stars": 3, "name": "No Marketing", "days": 180, "rules": {"no_marketing": true}, "perk": "word_of_mouth", "unlock": "gold_flowers",
		"desc": "No flyers, no ads: reputation has to come from happy customers.",
		"goals": [["reputation", 70, "Reach 70% reputation"]]},
	"tax_season": {"stars": 2, "name": "Tax Season", "days": 120, "survive": true, "fail": ["month_loss"],
		"rules": {"tax_mult": 2.0}, "perk": "tax_forecast", "unlock": "gold_desk",
		"desc": "Business tax is doubled. Finish 4 months, every one in profit from running the shop (show prizes and goal rewards don't count).", "goals": []},
	"inflation": {"stars": 2, "name": "Inflation", "days": 180, "survive": true, "fail": ["broke_month"],
		"rules": {"rent_rise": 150}, "perk": "expansion_25", "unlock": "pedestal_rainbow",
		"desc": "Rent goes up $150 every month ($750 more by the last month). Survive 6 months without ending a month in the red.", "goals": []},
	"fire_sale": {"stars": 3, "name": "Fire Sale", "days": 180, "rules": {"fish_price_mult": 0.7}, "unlock": "bargain_tank",
		"desc": "Fish sell for 30% less. Have one month with $500 operating profit.",
		"goals": [["best_month", 500, "A month with $500 operating profit"]]},
	# --- Breeding ---
	"mono_species": {"stars": 4, "name": "Mono-Species", "days": 180, "rules": {"only_species": "random"}, "unlock": "royal_guppy",
		"desc": "One species, picked at random when you start: customers won't buy anything else here, and every fish show is for that species.",
		"goals": [["fish_income", 5000, "Sell $5,000 of {species}"]]},
	"rainbow_shop": {"stars": 1, "name": "Rainbow Shop", "days": 180, "unlock": "rainbow_tank",
		"rules": {"rainbow_kinds": 12},
		"desc": "A showroom with something for everyone, every day: 12 kinds of fish on sale for a whole week.",
		"goals": [["rainbow_days", 7, "Keep 12 different kinds of fish (species and variety) on sale in the showroom for 7 days in a row"]]},
	"lucky_genes": {"stars": 4, "name": "Lucky Genes", "days": 360, "perk": "lucky", "unlock": "pedestal_mutant",
		"desc": "Mutations are rare. Breed lots of fish and get lucky.",
		"goals": [["mutations", 3, "Breed 3 different mutations"]]},
	"fast_breeder": {"stars": 4, "name": "Fast Breeder", "days": 30, "perk": "free_breeder", "unlock": "gold_breeding",
		"rules": {"extra_breeders": 1},
		"desc": "Fill the back room with fry, fast. You start with a second breeding tank.",
		"goals": [["fish_bred", 60, "Breed 60 fish"]]},
	"purebred": {"stars": 4, "name": "Purebred", "days": 240, "perk": "name_tags", "unlock": "pedestal_star",
		"desc": "Breed a perfect fish: the best of the best.",
		"goals": [["perfect_fish", 1, "Breed a perfect fish (every trait 90 or more)"]]},
	"no_imports": {"stars": 3, "name": "No Imports", "days": 90, "survive": true, "rules": {"no_market": true}, "perk": "import_discount", "unlock": "pedestal_green",
		"desc": "The fish market won't sell to you for 3 months. Breed what you sell.",
		"goals": [["fish_sold", 90, "Sell 90 fish"]]},
	# --- Customers and reputation ---
	"perfect_month": {"stars": 5, "name": "Perfect Month", "days": 360, "perk": "rep_gain", "unlock": "pedestal_cup",
		"desc": "A whole month with hardly a disappointed customer: 3 at most, out of at least 40.",
		"goals": [["perfect_months", 1, "A month with 3 or fewer disappointed customers"]]},
	"rush_hour": {"stars": 4, "name": "Rush Hour", "days": 60, "survive": true, "fail": ["rep_60"], "grace": 20,
		"rules": {"traffic_mult": 3.0, "start_rep": 70}, "unlock": "express_counter",
		"desc": "Three times the customers. You start at 70% reputation: keep it above 60% for 2 months.", "goals": []},
	"picky_clientele": {"stars": 3, "name": "Picky Clientele", "days": 150, "rules": {"picky": true}, "unlock": "wishlist_board",
		"desc": "Every customer wants one particular species and won't buy anything else.",
		"goals": [["fish_sold", 100, "Sell fish to 100 picky customers"]]},
	"comeback": {"stars": 2, "name": "Comeback", "days": 75, "rules": {"start_rep": 20}, "perk": "thick_skin", "unlock": "gold_tank",
		"desc": "The last owner ruined the shop's name. Start at 20% reputation and win the town back fast.",
		"goals": [["reputation", 70, "Reach 70% reputation"]]},
	# --- Staff and operations ---
	"solo_owner": {"stars": 1, "name": "Solo Owner", "days": 60, "survive": true, "fail": ["broke"],
		"rules": {"max_staff": 0, "owner_till": true}, "unlock": "gold_counter",
		"desc": "No staff for 2 months: you work the till and stock the shelves yourself, and nobody cleans. And the shop has to keep selling.",
		"goals": [["fish_sold", 40, "Sell 40 fish"]]},
	"skeleton_crew": {"stars": 4, "name": "Skeleton Crew", "days": 240, "rules": {"max_staff": 1, "owner_chores": true}, "perk": "first_hire", "unlock": "pedestal_goldfish",
		"desc": "Only one person on the payroll, ever. After closing you restock the shelves and clean the two dirtiest tanks yourself.",
		"goals": [["money", 10000, "Have $10,000 in the bank"]]},
	"clean_machine": {"stars": 2, "name": "Clean Machine", "days": 90, "survive": true, "fail": ["dirty"], "perk": "slow_dirt", "unlock": "pedestal_betta",
		"desc": "Never let a tank with fish in it get dirty (50%) for 3 months.", "goals": []},
	"power_outage": {"stars": 2, "name": "Power Outage", "days": 120, "survive": true, "fail": ["broke_month"],
		"rules": {"upkeep_mult": 2.0, "blackouts": true}, "unlock": "eco_tank",
		"desc": "Running costs are doubled and the power goes out about one day in four. Survive 4 months and finish with $10,000 of your own.",
		"goals": [["cash_clear", 10000, "Have $10,000 in the bank, not counting money you owe the bank"]]},
	# --- Shows and goals ---
	"show_champion": {"stars": 4, "name": "Show Champion", "days": 180, "perk": "show_prizes", "unlock": "gold_trophy_case",
		"desc": "Become the name to beat at the fish shows.",
		"goals": [["shows_won", 3, "Win 3 fish shows"]]},
	"underdog": {"stars": 2, "name": "Underdog Entry", "days": 240, "rules": {"rival_bonus": 12}, "unlock": "pedestal_silver",
		"desc": "Beat the fancy breeders with an ordinary fish. The rivals at these shows are a lot better than usual.",
		"goals": [["underdog_wins", 1, "Win a show with a common-variety fish"]]},
	"speedrun": {"stars": 5, "name": "Speedrun", "days": 90, "perk": "expansion_10", "unlock": "gold_plant",
		"rules": {"plot_price_mult": 1.3333},
		"desc": "Grow fast: buy a new wing within 3 months. Land costs a third more here (a side wing is $6,000).",
		"goals": [["wings", 1, "Buy a wing or rear extension (Expand; the Hall of Fame doesn't count)"]]},
	"ironman": {"stars": 2, "name": "Ironman", "days": 360, "survive": true, "rules": {"speed_lock": true}, "unlock": "gilded_goldfish",
		"desc": "One full year at normal speed: no pausing, no fast-forward.", "goals": []},
	# --- Big goals ---
	"grand_champion": {"stars": 2, "name": "Grand Champion", "days": 240, "unlock": "gold_bowls",
		"desc": "Take the top prize at a Grand Show.",
		"goals": [["grand_won", 1, "Win a Grand Show"]]},
	"crowd_pleaser": {"stars": 4, "name": "Crowd Pleaser", "days": 150, "unlock": "gold_bench",
		"desc": "Pack the shop with shoppers.",
		"goals": [["customers", 400, "Serve 400 customers"]]},
	"supply_store": {"stars": 2, "name": "Supply Store", "days": 120, "unlock": "gold_shelf",
		"desc": "Fish food, filters, plushies: sell, sell, sell.",
		"goals": [["items_sold", 600, "Sell 600 supplies and gifts"]]},
	"empire": {"stars": 5, "name": "Empire Builder", "days": 360, "unlock": "gold_statue",
		"rules": {"loan": "small", "plot_price_mult": 1.4},
		"desc": "Grow the shop into something big. You start with the small loan, and land costs 40% more here.",
		"goals": [["plots", 3, "Own 3 plots of land (Expand)"]]},
	"hall_famer": {"stars": 4, "name": "Hall of Famer", "days": 360, "unlock": "gold_tank_medium",
		"desc": "Win ribbons and retire the winners in style.",
		"goals": [["retired", 3, "Retire 3 show winners to the Hall of Fame"]]},
	"tycoon": {"stars": 5, "name": "Tycoon", "days": 720, "unlock": "pedestal_tycoon",
		"desc": "The long game: get rich.",
		"goals": [["money", 100000, "Have $100,000 in the bank"]]},
}

## Perks: small boosts for free-play games. "pick": counts towards MAX_PERKS (the rest are
## conveniences, always on once unlocked). "once": a head start used up the first time.
const PERKS := {
	"start_cash": {"name": "Penny Pincher", "desc": "+5% starting savings", "pick": true},
	"low_interest": {"name": "Good Credit", "desc": "Loans cost 1% less interest", "pick": true},
	"word_of_mouth": {"name": "Word of Mouth", "desc": "+3% customers", "pick": true},
	"tax_forecast": {"name": "Ledger", "desc": "The month estimate includes the tax you'll owe", "pick": false},
	"expansion_25": {"name": "Planning Permission", "desc": "25% off your first expansion (once)", "pick": true, "once": true},
	"expansion_10": {"name": "Quick Builder", "desc": "10% off your first expansion (once; doesn't stack with Planning Permission)", "pick": true, "once": true},
	"lucky": {"name": "Lucky Genes", "desc": "+2% chance of recipe varieties when breeding", "pick": true},
	"free_breeder": {"name": "Spare Tank", "desc": "Start with a second breeding tank (once)", "pick": true, "once": true},
	"name_tags": {"name": "Name Tags", "desc": "Name your fish (in a fish's close-up)", "pick": false},
	"import_discount": {"name": "Trade Account", "desc": "5% off fish from the market", "pick": true},
	"rep_gain": {"name": "Five-Star Service", "desc": "Happy customers lift reputation 2% more", "pick": true},
	"thick_skin": {"name": "Thick Skin", "desc": "Disappointed customers hurt reputation 10% less", "pick": true},
	"first_hire": {"name": "Loyal Hire", "desc": "Your first hire works for 5% less", "pick": true, "once": true},
	"slow_dirt": {"name": "Good Filters", "desc": "Tanks get dirty 10% more slowly", "pick": true},
	"show_prizes": {"name": "Show Sponsor", "desc": "+10% show prize money", "pick": true},
}

## Badges for beating challenges, across every game you play: [name, how many, unlock].
const MILESTONES := [
	["First Win", 1, ""],
	["Challenger", 5, ""],
	["Veteran", 10, ""],
	["Champion", 20, ""],
	["Completionist", -1, "gold_fig_tree"],  # -1: every challenge
]

const FAIL_TEXT := {
	"broke": "Lose if your money drops below $0",
	"broke_month": "Lose if a month ends with your money below $0",
	"month_loss": "Lose if a month makes an operating loss",
	"rep_60": "Lose if reputation falls under 60% (after the first %GRACE% days)",
	"dirty": "Lose if a tank with fish gets dirty (50%)",
}


## How a challenge can be lost, in words, for this challenge (fills in its grace period).
static func fail_text(key: String, c: Dictionary) -> String:
	return String(FAIL_TEXT[key]).replace("%GRACE%", str(int(c.get("grace", 10))))


static func milestone_target(m: Array) -> int:
	return LIST.size() if int(m[1]) < 0 else int(m[1])


## Three challenges to choose from: ones you haven't beaten come first, in random order.
static func deal(rng: RandomNumberGenerator, done: Array, avoid: Array = []) -> Array:
	var fresh: Array = []
	var beaten: Array = []
	for id in LIST:
		if avoid.has(id):
			continue
		(beaten if done.has(id) else fresh).append(id)
	_shuffle(rng, fresh)
	_shuffle(rng, beaten)
	var out: Array = (fresh + beaten).slice(0, 3)
	for id in LIST:
		if out.size() >= 3:
			break
		if not out.has(id):
			out.append(id)
	return out


static func _shuffle(rng: RandomNumberGenerator, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


## "30 days", "4 months", "1 year", "2 years".
## "★★★☆☆ Hard": the difficulty rating.
static func stars_text(c: Dictionary) -> String:
	var n: int = clampi(int(c.get("stars", 3)), 1, 5)
	return "★".repeat(n) + "☆".repeat(5 - n) + "  " + ["Easy", "Fair", "Tricky", "Hard", "Very hard"][n - 1]


static func days_text(days: int) -> String:
	if days < 60:
		return "%d days" % days
	var months := days / 30
	if months % 12 == 0:
		return "%d year%s" % [months / 12, "" if months == 12 else "s"]
	return "%d months" % months


## The twists in the rules, as short lines for the card.
static func rules_text(c: Dictionary) -> Array:
	var r: Dictionary = c.get("rules", {})
	var out: Array = []
	if r.has("start_money"):
		out.append("Start with $%s" % _commas(int(r["start_money"])))
	if r.has("loan"):
		out.append("Start with the %s ($%s)" % [String(Data.LOANS[r["loan"]]["name"]).to_lower(), _commas(int(Data.LOANS[r["loan"]]["amount"]))])
	if r.has("max_staff"):
		out.append("No staff at all" if int(r["max_staff"]) == 0 else "At most %d staff" % int(r["max_staff"]))
	if r.get("owner_till", false):
		out.append("You serve at the till yourself")
	if r.get("owner_chores", false):
		out.append("After closing you restock the shelves and clean the two dirtiest tanks")
	if r.has("rainbow_kinds"):
		out.append("Only fish on sale in showroom display tanks count")
	if r.has("plot_price_mult"):
		var m := float(r["plot_price_mult"])
		out.append(("Plots cost %d%% less" % int(round((1.0 - m) * 100.0))) if m < 1.0 else ("Plots cost %d%% more" % int(round((m - 1.0) * 100.0))))
	if r.has("payoff_lock_days"):
		out.append("No early loan payoff for the first %s" % days_text(int(r["payoff_lock_days"])))
	if r.has("rival_bonus"):
		out.append("Show rivals score +%d" % int(r["rival_bonus"]))
	if r.has("extra_breeders"):
		out.append("Start with %d extra breeding tank%s" % [int(r["extra_breeders"]), "" if int(r["extra_breeders"]) == 1 else "s"])
	if r.get("no_market", false):
		out.append("No fish from the market")
	if r.get("no_marketing", false):
		out.append("No marketing")
	if r.has("tax_mult"):
		out.append("Business tax x%d" % int(r["tax_mult"]))
	if r.has("rent_rise"):
		out.append("Rent +$%d every month" % int(r["rent_rise"]))
	if r.has("fish_price_mult"):
		out.append("Fish sell for %d%% less" % int(round((1.0 - float(r["fish_price_mult"])) * 100.0)))
	if r.has("only_species"):
		var sp: String = Game.only_species()
		if sp == "":
			out.append("Customers only buy one species, picked at random when you start; every show is for it")
		else:
			var pl: String = Game.species_plural(sp).to_lower()
			out.append("Customers only buy %s; every show is %s only" % [pl, pl])
	if r.has("traffic_mult"):
		out.append("x%d customers" % int(r["traffic_mult"]))
	if r.get("picky", false):
		out.append("Customers only buy the species they came for")
	if r.has("start_rep"):
		out.append("Start at %d%% reputation" % int(r["start_rep"]))
	if r.has("upkeep_mult"):
		out.append("Tank running costs x%d" % int(r["upkeep_mult"]))
	if r.get("blackouts", false):
		out.append("Power cuts about 1 day in 4: no customers on those days")
	if r.get("speed_lock", false):
		out.append("Normal speed only: no pause, no fast-forward")
	for f in c.get("fail", []):
		out.append(fail_text(f, c))
	return out


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## "Golden Rug + perk: Penny Pincher (+5% starting savings)".
static func reward_text(c: Dictionary) -> String:
	var parts: Array = []
	if c.has("unlock"):
		parts.append(Data.ITEMS[c["unlock"]]["name"] if Data.ITEMS.has(c["unlock"]) else prize_variety_name(c["unlock"]))
	if c.has("perk"):
		var p: Dictionary = PERKS[c["perk"]]
		parts.append("perk: %s (%s)" % [p["name"], p["desc"]])
	return " + ".join(PackedStringArray(parts))


## Prize fish varieties (unlocked like items): unlock id -> [species, variety].
const PRIZE_VARIETIES := {"royal_guppy": ["guppy", "royal"], "gilded_goldfish": ["goldfish", "gilded"]}


static func prize_variety_name(unlock: String) -> String:
	var sv: Array = PRIZE_VARIETIES.get(unlock, [])
	if sv.is_empty():
		return unlock
	const FishData := preload("res://scripts/fish_data.gd")
	return "%s %s (in the fish market)" % [FishData.VARIETIES[sv[0]][sv[1]]["name"], Data.SPECIES[sv[0]]["name"]]


## A goal's label, with {species} filled in (the Mono-Species pick, once you've started).
static func goal_label(g: Array) -> String:
	var t: String = g[2]
	if t.contains("{species}"):
		var sp: String = Game.only_species()
		t = t.replace("{species}", Game.species_plural(sp).to_lower() if sp != "" else "the chosen species")
	return t
