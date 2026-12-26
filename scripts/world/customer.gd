extends "res://scripts/world/walker.gd"
## A shopper. Comes in the front door, wanders between a few tanks and shelves looking at
## them, picks up fish or supplies they like, queues at the till and pays the cashier, then
## leaves. With nobody at the till they give up after a while, put everything back and
## leave disappointed, as does anyone who wanted something and found nothing.

const LOOK_TIME := Vector2(2.0, 4.5)
const PAY_TIME := 1.6
## Game seconds they'll wait in the till queue before giving up.
const PATIENCE := 35.0
const Heatmap := preload("res://scripts/world/heatmap.gd")
## Our own Blender-made shoppers.
const PEOPLE := [
	"res://assets/custom/Customer_angler.glb", "res://assets/custom/Customer_dad.glb",
	"res://assets/custom/Customer_denim.glb", "res://assets/custom/Customer_grandma.glb",
	"res://assets/custom/Customer_grandpa.glb", "res://assets/custom/Customer_hoodie.glb",
	"res://assets/custom/Customer_office.glb", "res://assets/custom/Customer_runner.glb",
	"res://assets/custom/Customer_student.glb", "res://assets/custom/Customer_sundress.glb",
]

var wants_fish := false
## The kind of fish they'd most like (a species id), if they want fish.
var favourite := ""
## What sort of shopper (a key of Data.CUSTOMER_TYPES).
var ctype := "hobbyist"
var _saw_favourite := false
## Saw a fish of their favourite species that they'd actually buy (right stars / fancy).
var _saw_match := false
var wants_supplies := false
## [{"kind": "fish"/"item", "name", "price", "from": the tank or shelf, "fish": {...} or "product": id}]
var basket: Array = []
## Asking you about a 4★+ fish: {fish, name, price} and the tank it's in.
var _ask: Dictionary = {}
var _ask_tank: Node = null
var done := false
## walk, look, queue, waiting (at their queue spot), pay, leave
var state := "walk"

var _rng := RandomNumberGenerator.new()
var _plan: Array = []
var _target_obj: Node3D
var _timer := 0.0
var _patience := PATIENCE
# What they found, to say why they left empty-handed (see _unhappy_reason).
var _saw_tank := false
var _tank_had_fish := false
var _saw_shelf := false
var _shelf_had_stock := false
var _till_fail := false
## A Shop Assistant pointed them somewhere: their staff id, and how much was in the basket then
## (the assistant's commission is on what they buy after).
var _helped_by := -1
var _help_from := 0
var _asked := false
## Shopper number for the game log.
var shopper_no := 0


func setup(p_world: Node, seed_value: int) -> void:
	world = p_world
	shopper_no = Game.next_shopper()
	walk_speed = 1.7
	_rng.seed = seed_value
	ctype = world.pick_customer_type(_rng)
	Game.add_stat("ct_" + ctype)
	var roll := _rng.randf()
	wants_fish = roll < 0.75 or ctype == "collector" or ctype == "family"
	wants_supplies = roll > 0.45
	if wants_fish:
		favourite = _pick_favourite()
		if Game.only_species() != "":
			favourite = Game.only_species()
		if favourite != "":
			Game.add_stat("want_" + favourite)  # for Reports > Popular fish
	_make_body(PEOPLE[_rng.randi() % PEOPLE.size()])
	var t: Dictionary = Data.CUSTOMER_TYPES[ctype]
	if t["icon"] != "":
		var tag := BuildUtil.label(self, t["icon"], Vector3(0, 2.05, 0), 0.005)
		BuildUtil.hideable(tag)
		tag.modulate = t["color"]
	_plan_visits()


func _ready() -> void:
	_next_stop()


## Every species is liked, but ones shown off in trophy cabinets, Hall of Fame tanks and
## retired-fish bowls draw more fans.
func _pick_favourite() -> String:
	var weights: Dictionary = world.species_interest()
	var total := 0.0
	for s in weights:
		total += float(weights[s])
	var r := _rng.randf() * total
	for s in weights:
		r -= float(weights[s])
		if r <= 0.0:
			return s
	return weights.keys()[0]


func _plan_visits() -> void:
	var options: Array = []
	for obj in world.objects():
		if obj.room() != "show":
			continue
		if obj.def["kind"] == "tank" or obj.def["kind"] == "shelf" or obj.def["kind"] == "pedestal" or obj.def["kind"] == "trophies" 				or (obj.def["kind"] == "decor" and (float(obj.def.get("appeal", 0.0)) >= 10.0 or obj.def.get("draws", "") == ctype)):
			options.append(obj)
	# Better-looking tanks draw people in: rank by appeal plus a bit of chance.
	var scored: Array = []
	for o in options:
		scored.append([_interest(o), o])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var n := mini(scored.size(), _rng.randi_range(2, 4) + (1 if world.has_bench() else 0))
	_plan = scored.slice(0, n).map(func(x): return x[1])
	_plan.shuffle()
	# Some come to see the Hall of Fame as well.
	var sights: Array = world.hall_sights()
	if not sights.is_empty() and _rng.randf() < 0.35 + world.hall_bonus():
		_plan.insert(_rng.randi() % (_plan.size() + 1), sights[_rng.randi() % sights.size()])


func _interest(obj: Node) -> float:
	var v := _rng.randf() * 40.0
	if obj.def["kind"] == "tank":
		v += obj.appeal() * (1.0 if wants_fish else 0.4)
	elif obj.def["kind"] == "shelf":
		v += 30.0 if wants_supplies else 0.0
		v += float(obj.best_sale()) * 0.6  # a sale draws people over
	else:
		v += float(obj.def.get("appeal", 0.0))
		if ctype == "show_fan" and (obj.def["kind"] == "pedestal" or obj.def["kind"] == "trophies"):
			v += 60.0
	if obj.def.get("showfish", false):
		v += 20.0 + (40.0 if ctype == "show_fan" else 0.0)
	if obj.def.get("draws", "") == ctype:
		v += 25.0
	return v


func _next_stop() -> void:
	while not _plan.is_empty():
		var obj: Node3D = _plan.pop_front()
		if is_instance_valid(obj) and obj.is_inside_tree():
			_target_obj = obj
			_go(obj.visit_point())
			state = "walk"
			return
	_target_obj = null
	if not _asked and _ask_for_help():
		_next_stop()
		return
	if not basket.is_empty() and world.counter() != null:
		state = "queue"
		_go(world.join_queue(self))
	else:
		_leave()


func _leave() -> void:
	if not done:
		done = true
		Game.add_stat("customers")
		var wanted := wants_fish or wants_supplies
		if basket.is_empty() and wanted:
			Game.add_stat("unhappy")
			Game.rate_visit(false)
			var why := _unhappy_reason()
			Game.note_unhappy(why, favourite, want_label() if wants_fish and favourite != "" else "")
			var text: String = Game.UNHAPPY_REASONS[why]
			if (why == "no_species" or why == "no_match") and favourite != "":
				text = "No %s for sale" % want_label()
			_say("☹ " + text, Color("#ff8a7a"))
			Game.add_log("shopper", "Shopper #%d (%s, wanted %s) left unhappy: %s" % [shopper_no, ctype, _wants_text(), text])
		else:
			Game.add_stat("happy")
			Game.rate_visit(true)
	state = "leave"
	_go(L.STREET_SPOT + Vector3(_rng.randf_range(-6.0, 6.0), 0, 0))


## About to leave without what they came for: a free Shop Assistant on the floor points them
## to a display tank with their kind of fish (or a shelf with stock). True if they got help.
func _ask_for_help() -> bool:
	_asked = true
	var target: Node3D = null
	var what := ""
	if wants_fish and favourite != "" and not _saw_favourite:
		for o in world.objects():
			if o.has_method("has_species_for_sale") and o.room() == "show" and o.issue != "sick" and o.has_species_for_sale(favourite):
				target = o
				what = Data.SPECIES[favourite]["name"]
				break
	if target == null and wants_supplies and not _shelf_had_stock:
		for o in world.objects():
			if o.def["kind"] == "shelf" and o.has_stock():
				target = o
				what = "Supplies"
				break
	if target == null:
		return false
	var helper: Node3D = null
	for s in world.staff_nodes():
		if s.can_help() and (helper == null or s.global_position.distance_to(global_position) < helper.global_position.distance_to(global_position)):
			helper = s
	if helper == null:
		return false
	helper.help(self, what)
	Game.add_log("staff", "%s (Shop Assistant) sent shopper #%d to %s for %s" % [helper.info["name"], shopper_no, target.display_name(), what])
	_helped_by = int(helper.info["id"])
	_help_from = basket.size()
	_plan.append(target)
	_say("Thanks!", Color("#e2c9ff"))
	Game.add_stat("helped")
	return true


## The fish they're after, with their shopper type's rules: "1-3★ Guppy",
## "4★+ or bred-variety Guppy", or just "Guppy".
func want_label() -> String:
	var name: String = Data.SPECIES[favourite]["name"] if favourite != "" else "fish"
	var t: Dictionary = Data.CUSTOMER_TYPES[ctype]
	if t.has("max_stars"):
		return "1-%d★ %s" % [int(t["max_stars"]), name]
	if t.get("fancy", false):
		return "4★+ or bred-variety %s" % name
	return name


func _wants_text() -> String:
	var w: Array = []
	if wants_fish:
		w.append(want_label() if favourite != "" else "any fish")
	if wants_supplies:
		w.append("supplies")
	return " and ".join(PackedStringArray(w)) if not w.is_empty() else "nothing"


## Why they're leaving with nothing (a key of Game.UNHAPPY_REASONS).
func _unhappy_reason() -> String:
	if _till_fail:
		return "till"
	if wants_fish:
		if not _saw_tank:
			return "no_tank"
		if not _tank_had_fish:
			return "no_fish"
		if not _saw_favourite:
			return "no_species"
		if favourite != "" and not _saw_match:
			return "no_match"
		if not wants_supplies or _shelf_had_stock:
			return "not_tempted"
	if not _saw_shelf:
		return "no_shelf"
	if not _shelf_had_stock:
		return "empty_shelf"
	return "not_tempted"


## The till queue shuffled forward.
func set_queue_spot(p: Vector3) -> void:
	if state == "queue" or state == "waiting":
		state = "queue"
		_go(p)


## Called by the world when they're at the front and a cashier is ready.
func start_paying() -> void:
	state = "pay"
	_timer = PAY_TIME * world.pay_time_mult()
	_play("idle")


func _physics_process(delta: float) -> void:
	var ts := _ts()
	if ts <= 0.0:
		return
	delta *= ts
	match state:
		"walk", "queue", "leave":
			world.heatmap.add(Heatmap.WALK, global_position, delta)
			if _step(delta):
				_arrived()
		"look":
			world.heatmap.add(Heatmap.BROWSE, global_position, delta)
			_timer -= delta
			if _target_obj != null and is_instance_valid(_target_obj):
				_face(_target_obj.global_position)
			if _timer <= 0.0:
				_decide()
				if state != "ask":
					_next_stop()
		"ask":
			# Waiting for your OK; gives up after a day (the fish stays yours).
			if _ask_tank != null and is_instance_valid(_ask_tank):
				_face(_ask_tank.global_position)
			_timer -= delta
			if _timer <= 0.0:
				answer_ask(false, true)
		"waiting":
			world.heatmap.add(Heatmap.WAIT, global_position, delta)
			var counter: Node3D = world.counter()
			if counter != null:
				_face(counter.global_position)
			_patience -= delta
			if _patience < PATIENCE * 0.5 and _clip != "foot_tap" and _rng.randf() < 0.01:
				_play("foot_tap")
			if _patience <= 0.0:
				_give_up()
		"pay":
			world.heatmap.add(Heatmap.WAIT, global_position, delta)
			_timer -= delta
			if _timer <= 0.0:
				_pay()


func _arrived() -> void:
	match state:
		"walk":
			state = "look"
			_timer = _rng.randf_range(LOOK_TIME.x, LOOK_TIME.y)
			_play("inspect" if _rng.randf() < 0.5 else "idle")
		"queue":
			state = "waiting"
			_play("idle")
		"leave":
			queue_free()


func _decide() -> void:
	if _target_obj == null or not is_instance_valid(_target_obj):
		return
	_target_obj.traffic[0] += 1
	var kind: String = _target_obj.def["kind"]
	if _target_obj.room() == "hall" or kind == "trophies" or kind == "bowls" or kind == "pedestal" \
			or (kind == "tank" and _target_obj.is_showfish()):
		_say("★", Color("#ffd45c"))
	elif kind == "tank" and wants_fish and _count("fish") < int(Data.CUSTOMER_TYPES[ctype]["fish"]):
		_saw_tank = true
		if _target_obj.has_for_sale():
			_tank_had_fish = true
		var prefs := _prefs()
		if _target_obj.has_species_for_sale(favourite):
			_saw_favourite = true
			if _target_obj.has_match(favourite, prefs):
				_saw_match = true
		var got: Dictionary = _target_obj.try_sell(_rng, favourite, prefs)
		if got.get("kind", "") == "ask":
			_ask = got
			_ask_tank = _target_obj
			state = "ask"
			_timer = Game.DAY_SECONDS
			_play("idle")
			_say("? " + String(got["name"]), Color("#ffd45c"))
			Game.add_log("shopper", "Shopper #%d asked to buy %s for $%d" % [shopper_no, got["name"], int(got["price"])])
			Game.sale_asked.emit({"customer": self, "tank": _target_obj, "fish": got["fish"], "price": int(got["price"]), "name": got["name"]})
			return
		if not got.is_empty():
			got["from"] = _target_obj
			basket.append(got)
			_say("♥", Color("#ff8fb0"))
			world.auto_stock(_target_obj)
	elif kind == "shelf" and not wants_supplies and _target_obj.best_sale() > 0:
		# Not here for supplies, but a sale might tempt them into one.
		if _rng.randf() < _target_obj.best_sale() / 100.0:
			var got1: Array = _target_obj.take_any(_rng, 1)
			if int(got1[1]) > 0:
				var p1: Dictionary = Data.PRODUCTS[got1[0]]
				basket.append({"kind": "item", "name": p1["name"], "price": sale_price(got1[0]), "product": got1[0], "from": _target_obj})
				_say("✓", Color("#9dffa8"))
	elif kind == "shelf" and wants_supplies:
		_saw_shelf = true
		if not _target_obj.has_stock():
			return
		_shelf_had_stock = true
		var got: Array = _target_obj.take_any(_rng, _rng.randi_range(1, 3))
		var n: int = got[1]
		if n > 0:
			var id: String = got[0]
			var p: Dictionary = Data.PRODUCTS[id]
			for i in n:
				basket.append({"kind": "item", "name": p["name"], "price": sale_price(id), "product": id, "from": _target_obj})
			_say("✓", Color("#9dffa8"))


## Your answer about the 4★+ fish they asked for. Yes: it goes in their basket (if it's
## still there). No, or no answer in time: it stays.
func answer_ask(yes: bool, timed_out: bool = false) -> void:
	if state != "ask":
		return
	var f: Dictionary = _ask.get("fish", {})
	var t: Node = _ask_tank
	var ok: bool = t != null and is_instance_valid(t) and not f.is_empty() and t.fish.has(f)
	if ok:
		t.asked_ids.erase(int(f["id"]))
	if yes and ok:
		t.remove_fish(int(f["id"]))
		basket.append({"kind": "fish", "fish": f, "name": _ask["name"], "price": int(_ask["price"]), "from": t})
		_say("♥", Color("#ff8fb0"))
		Game.add_log("shopper", "You let shopper #%d buy %s" % [shopper_no, _ask["name"]])
		world.auto_stock(t)
		world.objects_changed()
		Game.fish_changed.emit()
	else:
		_say("Oh well", Color("#cfd8dc"))
		Game.add_log("shopper", "Shopper #%d %s %s" % [shopper_no, "gave up waiting for" if timed_out else "was told no to", _ask.get("name", "a fish")])
	_ask = {}
	_ask_tank = null
	state = "look"
	Game.sale_ask_done.emit(self)
	_next_stop()


## A product's shelf price after any sale.
func sale_price(id: String) -> int:
	return int(round(float(Data.PRODUCTS[id]["price"]) * (1.0 - Game.sale_pct("p:" + id) / 100.0)))


## What this shopper will buy and pay (see Data.CUSTOMER_TYPES), for Tank.try_sell.
func _prefs() -> Dictionary:
	var t: Dictionary = Data.CUSTOMER_TYPES[ctype]
	var p := {"price": float(t["price"]), "bonus": world.type_bonus_near(_target_obj.global_position, ctype, _target_obj)}
	if _helped_by >= 0:
		p["bonus"] = float(p["bonus"]) + 0.15  # a friendly word from the assistant helps
	if t.has("max_stars"):
		p["max_stars"] = int(t["max_stars"])
	if t.get("fancy", false):
		p["fancy"] = true
	return p


func _count(kind: String) -> int:
	var n := 0
	for b in basket:
		if b["kind"] == kind:
			n += 1
	return n


func _pay() -> void:
	var total := 0
	for b in basket:
		total += int(b["price"])
		if is_instance_valid(b["from"]):
			b["from"].traffic[1] += 1
		if b["kind"] == "fish":
			Game.earn(int(b["price"]), "fish_sales")
			Game.add_stat("fish_income", int(b["price"]))
			Game.add_stat("fish_sold")
			Game.add_stat("sold_" + String(b["fish"]["species"]))
			Game.add_stat("soldv_%s:%s" % [b["fish"]["species"], b["fish"].get("variety", "")])
		else:
			Game.earn(int(b["price"]), "supply_sales")
			Game.add_stat("items_sold")
	# The Shop Assistant's commission on what they bought after being helped.
	if _helped_by >= 0:
		var helped := 0
		for i in range(_help_from, basket.size()):
			helped += int(basket[i]["price"])
		var cut := int(round(helped * float(Data.STAFF["helper"]["commission"])))
		if cut > 0:
			Game._force_spend(cut, "commission")
			Game.add_stat("commission", cut)
	Game.add_log("sale", "Shopper #%d (%s) paid $%d for %s" % [shopper_no, ctype, total,
		", ".join(PackedStringArray(basket.map(func(b): return "%s $%d" % [b["name"], int(b["price"])])))])
	world.left_till(self, true)
	if total > 0:
		Sfx.play("sale")
		world.float_text(global_position + Vector3(0, 2.3, 0), "+$%d" % total, Color("#7dff8a"))
	_leave()


## Nobody served them: everything goes back (fish to storage, supplies to the stockroom).
func _give_up() -> void:
	for b in basket:
		if b["kind"] == "fish":
			Game.store_fish(b["fish"])
		else:
			Game.stockroom[b["product"]] = int(Game.stockroom.get(b["product"], 0)) + 1
	Game.add_log("shopper", "Shopper #%d gave up waiting at the till and put %d things back" % [shopper_no, basket.size()])
	basket.clear()
	Game.stock_changed.emit()
	Game.add_stat("gave_up")
	world.left_till(self)
	_till_fail = true
	_leave()
