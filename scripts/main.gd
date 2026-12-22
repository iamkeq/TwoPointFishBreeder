extends Node3D
## The shop: lighting, the building, everything you've built, the customers, the camera,
## the build tool and the HUD. Also answers questions the objects ask (decor appeal near a
## tank, where the till is) and runs the queue at the till.

const Data := preload("res://scripts/data.gd")
const FishData := preload("res://scripts/fish_data.gd")
const L := preload("res://scripts/world/layout.gd")
const Building := preload("res://scripts/world/building.gd")
const CameraRig := preload("res://scripts/world/camera_rig.gd")
const BuildTool := preload("res://scripts/world/build_tool.gd")
const Placeable := preload("res://scripts/world/placeable.gd")
const Tank := preload("res://scripts/world/tank.gd")
const Shelf := preload("res://scripts/world/shelf.gd")
const TrophyCase := preload("res://scripts/world/trophy_case.gd")
const BowlShelf := preload("res://scripts/world/bowl_shelf.gd")
const StoragePool := preload("res://scripts/world/storage_pool.gd")
const Customer := preload("res://scripts/world/customer.gd")
const Staff := preload("res://scripts/world/staff.gd")
const Heatmap := preload("res://scripts/world/heatmap.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const BuildUtil := preload("res://scripts/lib/build_util.gd")
const Profile := preload("res://scripts/profile.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Display := preload("res://scripts/display.gd")

## Seconds (game time at 1x) between customers with no reputation or marketing. Scales with
## the day length (0.75 x Game.DAY_SECONDS), so the number of customers per day stays the same.
const BASE_SPAWN := 15.0
## Next day the "empty showroom tank" reminder may show.
var _next_empty_nudge := 0
## Most customers in the shop at once; more once the building has grown (any wing, the
## rear extension or the Hall of Fame).
const MAX_CUSTOMERS := 36
const MAX_CUSTOMERS_BIG := 50
## Appeal a show award on the showroom wall adds to each tank near it.
const AWARD_APPEAL := 3.0

var building: Node3D
var nav: NavigationRegion3D
var objects_root: Node3D
var customers_root: Node3D
var staff_root: Node3D
var rig: Node3D
var tool: Node
var hud: CanvasLayer
var walls_down := false
var heatmap: Heatmap
## Name labels over tanks, staff and shoppers (the top bar's Labels button; kept between games).
var labels_on := true

var _till_queue: Array = []
var _spawn_t := 3.0
var _rebake_pending := false
var _customer_seed := 1
## Counter instance id -> the cashier working it.
var _cashiers := {}
## The 0.5 m placement grid shown over the floor while building.
var _build_grid: MeshInstance3D


func _ready() -> void:
	Display.apply_saved()
	_environment()
	nav = NavigationRegion3D.new()
	nav.name = "Navigation"
	var nm := NavigationMesh.new()
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.agent_radius = 0.3
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.2
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Placeable.LAYER_SOLID
	nav.navigation_mesh = nm
	add_child(nav)
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.1)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.1)
	var loading: Dictionary = Game.pending_load
	Game.pending_load = {}
	if not loading.is_empty():
		Game.from_dict(loading["game"])
	L.apply_plots(Game.owned_plots)
	building = Building.new()
	building.name = "Building"
	nav.add_child(building)
	Game.day_passed.connect(_auto_stock_all)
	Game.kinds_probe = kinds_for_sale
	Game.show_home_probe = _show_fish_home
	Game.show_tanks_probe = show_tanks
	Game.started.connect(_on_started)
	Game.day_passed.connect(_owner_chores)
	building.award_blockers = func():
		if objects_root == null:
			return []
		return objects().filter(func(o): return not o.def.get("walkable", false)).map(
			func(o): return [o.rect(), float(o.def.get("height", 1.0))])
	building.build()
	_fit_nav_area()
	Game.plots_changed.connect(_on_plots_changed)
	_build_grid = MeshInstance3D.new()
	_build_grid.name = "BuildGrid"
	_build_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_grid.visible = false
	add_child(_build_grid)
	_fit_build_grid()
	heatmap = Heatmap.new()
	heatmap.name = "Heatmap"
	add_child(heatmap)
	objects_root = Node3D.new()
	objects_root.name = "Objects"
	nav.add_child(objects_root)
	customers_root = Node3D.new()
	customers_root.name = "Customers"
	add_child(customers_root)
	staff_root = Node3D.new()
	staff_root.name = "Staff"
	add_child(staff_root)
	rig = CameraRig.new()
	rig.name = "Camera"
	add_child(rig)
	rig.look_at_point(Vector3(0, 0, -0.5), 30.0, 25.0)
	set_labels(bool(Profile.data().get("labels_on", true)), false)
	tool = BuildTool.new()
	tool.name = "BuildTool"
	tool.world = self
	tool.rig = rig
	add_child(tool)
	hud = Hud.new()
	hud.world = self
	add_child(hud)
	if loading.is_empty():
		_starting_shop()
	else:
		_restore(loading["world"])
		Game.set_speed(0)
		Game.notify.emit.call_deferred("Loaded: " + Game.date_text() + "  (paused; press Space to carry on)")
	# Test runs (--screenshot) never touch your autosave.
	if not Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--screenshot")):
		Game.autosave_wanted.connect(func(): SaveGame.save(SaveGame.AUTO, self))
		# A new game is autosaved straight away, so "Load autosave" is always this game. The last
		# game's autosave is kept first, as "previous autosave".
		Game.started.connect(func():
			SaveGame.keep_previous_autosave()
			Game.autosave_wanted.emit.call_deferred())
	Game.staff_changed.connect(_sync_staff)
	_sync_staff()
	Game.month_ended.connect(func(_r): _count_showcases())
	Game.month_ended.connect(func(_r): _roll_traffic())
	Game.awards_changed.connect(_refresh_trophies)
	Game.awards_changed.connect(func(): building.refresh_awards())
	Game.fish_delivered.connect(_on_fish_delivered)
	rebake()


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("#5d9ad8")
	mat.sky_horizon_color = Color("#cfe5f2")
	mat.ground_horizon_color = Color("#cfe5f2")
	mat.ground_bottom_color = Color("#7a8f6a")
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)


func _process(delta: float) -> void:
	building.update_cutaway(rig.view_dir(), walls_down)
	_build_grid.visible = tool.is_busy()
	var ts: float = Game.time_scale()
	if ts <= 0.0:
		return
	_serve_queue()
	_spawn_t -= delta * ts
	if _spawn_t <= 0.0:
		_spawn_t = BASE_SPAWN / customer_rate() * randf_range(0.6, 1.4)
		if counter() != null and customers_root.get_child_count() < customer_cap() and not Game.blackout:
			_spawn_customer()


## How many times more customers than a bare shop with an average reputation.
func customer_rate() -> float:
	var r := 0.6 + Game.reputation / 100.0
	r *= 1.0 + float(Data.MARKETING[Game.marketing]["boost"])
	r *= 1.0 + minf(showroom_appeal(), 400.0) / 400.0
	r *= 1.0 + hall_bonus()
	r *= 1.0 + show_bonus()
	r *= float(Game.rule("traffic_mult", 1.0))
	if Game.has_perk("word_of_mouth"):
		r *= 1.03
	return r


## A kind of customer for the next shopper: the usual mix, more of whatever your decor
## draws in, more collectors as you breed new varieties and more show fans as you win.
func pick_customer_type(rng: RandomNumberGenerator) -> String:
	var w := {}
	for t in Data.CUSTOMER_TYPES:
		w[t] = float(Data.CUSTOMER_TYPES[t]["weight"])
	w["collector"] += minf(Game.discovered.size(), 15.0)
	w["show_fan"] += minf(int(Game.totals.get("shows_won", 0)) * 2.0, 14.0)
	var drawn := {}
	for o in objects():
		var d: String = o.def.get("draws", "")
		if o is Tank and o.theme != "":
			d = Data.TANK_THEMES[o.theme].get("draws", d)
		if d != "" and o.room() == "show":
			drawn[d] = int(drawn.get(d, 0)) + 1
	for d in drawn:
		w[d] += minf(drawn[d], 3) * 5.0
	if not objects().any(func(o): return o.def["kind"] == "pedestal" or o.def["kind"] == "trophies"):
		w["show_fan"] *= 0.3
	var total := 0.0
	for t in w:
		total += w[t]
	var r := rng.randf() * total
	for t in w:
		r -= w[t]
		if r <= 0.0:
			return t
	return "hobbyist"


## Extra chance a customer of `type` buys at a tank at `p`: decor nearby they like (and the
## tank's own theme), +0.1 each, at most +0.3.
func type_bonus_near(p: Vector3, type: String, tank: Node) -> float:
	var b := 0.0
	if tank != null and tank.theme != "" and Data.TANK_THEMES[tank.theme].get("draws", "") == type:
		b += 0.15
	if tank != null and tank.def.get("draws", "") == type:
		b += 0.15
	for o in objects():
		if o.def.get("draws", "") != type or o == tank or o is Tank:
			continue
		if Vector2(o.position.x - p.x, o.position.z - p.z).length() < Data.APPEAL_RADIUS:
			b += 0.1
	return minf(b, 0.3)


## Benches in the showroom: shoppers stay a little longer (one more look around).
func has_bench() -> bool:
	return objects().any(func(o): return o.room() == "show" and String(o.def.get("model", "")).contains("Bench"))


## Different kinds (species and variety) of grown fish for sale in the showroom right now.
func kinds_for_sale() -> int:
	var kinds := {}
	for o in objects():
		if o is Tank and o.room() == "show" and not o.is_breeding() and not o.is_holding() and not o.in_hall() and o.issue != "sick":
			for f in o.fish:
				if FishData.is_adult(f) and Data.for_sale(f):
					kinds[String(f["species"]) + ":" + String(f["variety"])] = true
	return kinds.size()


## Challenge rule "owner_chores": after closing the owner fills every shelf from the
## stockroom and cleans the two dirtiest tanks with fish in them.
func _owner_chores() -> void:
	if not Game.rule("owner_chores", false):
		return
	var tanks: Array = []
	for o in objects():
		if o is Shelf:
			o.fill_now()
		elif o is Tank and not o.fish.is_empty() and o.dirt > 15.0:
			tanks.append(o)
	tanks.sort_custom(func(a, b): return a.dirt > b.dirt)
	for t in tanks.slice(0, 2):
		t.clean()


## The game has started (start screen done): a one-time Spare Tank perk, and any extra
## breeding tanks a challenge starts you with.
func _on_started() -> void:
	if float(Game.rule("plot_price_mult", 1.0)) != 1.0:
		building.rebuild()  # the FOR SALE signs show the challenge's prices
	for i in int(Game.rule("extra_breeders", 0)):
		_build_free("tank_breeding", "back")
	if Game.has_perk("free_breeder") and not Game.perks_used.has("free_breeder"):
		Game.perks_used.append("free_breeder")
		if _build_free("tank_breeding", "back") != null:
			Game.notify.emit("Spare Tank perk: a second breeding tank is in the back room.")


## How long paying takes: the owner is slower than a cashier, an express till faster.
func pay_time_mult() -> float:
	var c := counter()
	var m := float(c.def.get("pay_speed", 1.0)) if c != null else 1.0
	var who: Node3D = cashier_for(c) if c != null else null
	if c != null and who == null:
		m *= 1.5  # the owner serving
	elif who != null:
		m *= Game.staff_work_time(who.info)
	return m


## Market fish go into the Order Tank, where nothing takes them until you move them. If it's
## full they go to a holding tank, then storage (where auto-stock can find them).
func _on_fish_delivered(list: Array) -> void:
	var safe := 0
	var held := 0
	for f in list:
		var put := false
		for t in order_tanks():
			if t.fish.size() < t.capacity() and t.add_fish(f):
				put = true
				safe += 1
				break
		if not put:
			for t in open_holding_tanks():
				if t.fish.size() < t.capacity() and t.add_fish(f):
					put = true
					held += 1
					break
		if not put:
			Game.fish_storage.append(f)
	var over := list.size() - safe - held
	if safe == list.size():
		Game.notify.emit("%d fish delivered to your Keep Tank for orders" % safe)
	else:
		var parts: Array = []
		if safe > 0:
			parts.append("%d to your Keep Tank for orders" % safe)
		if held > 0:
			parts.append("%d to a holding tank" % held)
		if over > 0:
			parts.append("%d to storage" % over)
		Game.notify.emit("Fish delivered: %s. %s" % [", ".join(PackedStringArray(parts)),
			"Your Keep Tank for orders is full, so auto-stock can take the rest." if not order_tanks().is_empty() else "Build a Keep Tank (Tanks) set to market deliveries to keep them safe from auto-stock."])


## A show entry going back to the tank it came from (see Game.show_home_probe). In a display
## tank it's for sale again as before; anywhere else it stays kept off sale.
func _show_fish_home(f: Dictionary, num: int, keep_was: Variant) -> String:
	for o in objects():
		if o is Tank and o.number == num and (not o.in_hall() or o.is_showfish()):
			var display: bool = not o.is_breeding() and not o.is_holding() and not o.is_showfish()
			if display:
				if keep_was == null:
					f.erase("keep")
				else:
					f["keep"] = keep_was
			if o.is_star() and o.fish.size() >= o.capacity():
				# A Star Breeding Tank refilled itself while it was away: it takes its place back.
				for g in o.fish:
					if g.get("sex", "") == f.get("sex", "") and o.star_matches(f):
						Game.store_fish(o.remove_fish(int(g["id"])))
						break
			if o.add_fish(f):
				objects_changed()
				return o.display_name()
			f["keep"] = true
			return ""
	return ""


## Show or hide the name labels (their own render layer, so nothing else changes).
func set_labels(on: bool, remember: bool = true) -> void:
	labels_on = on
	rig.camera.set_cull_mask_value(BuildUtil.LABEL_LAYER, on)
	if remember:
		Profile.data()["labels_on"] = on
		Profile.save_settings()


## Display tanks set to auto-stock take grown fish of the chosen kind from storage and the
## holding tanks (never breeding tanks) until they're full, best stars first. Show winners
## and fish marked "keep" are left where they are. Returns how many went in.
func auto_stock(tank: Node) -> int:
	if not (tank is Tank) or tank.auto_stock.is_empty() or tank.is_breeding() or tank.is_holding() or tank.in_hall() or tank.is_showfish() 			or tank.issue == "sick" or tank.issue == "cracked":
		return 0
	var want: Dictionary = tank.auto_stock
	var pool: Array = []
	var reserved := Game.show_reserved_id()
	for f in Game.fish_storage:
		if int(f["id"]) != reserved and auto_stock_match(f, want):
			pool.append([f, null])
	for h in open_holding_tanks():
		for f in h.fish:
			if auto_stock_match(f, want):
				pool.append([f, h])
	pool.sort_custom(func(a, b): return int(a[0]["stars"]) > int(b[0]["stars"]))
	var moved := 0
	for p in pool:
		if tank.fish.size() >= tank.capacity():
			break
		var id := int(p[0]["id"])
		var got: Dictionary = Game.take_stored_fish(id) if p[1] == null else p[1].remove_fish(id)
		if got.is_empty():
			continue
		if tank.add_fish(got):
			moved += 1
		elif p[1] == null:
			Game.store_fish(got)
		else:
			p[1].add_fish(got)
	if moved > 0:
		Game.add_log("stock", "Auto-stock put %d fish into %s" % [moved, tank.display_name()])
		objects_changed()
		Game.fish_changed.emit()
	return moved


## Days a newly bred variety is held back from auto-stock (for you to decide first).
const NEW_FIND_DAYS := 3


static func auto_stock_match(f: Dictionary, want: Dictionary) -> bool:
	var sp: String = want.get("species", "")
	if (sp != "*" and f["species"] != sp) or not Data.FishData.is_adult(f) or not Data.for_sale(f):
		return false
	if f.get("new_find", false) and Game.abs_day - int(f.get("found_day", -99)) < NEW_FIND_DAYS:
		return false  # a new variety waits a few days for you to put it out yourself
	var vs: Array = auto_varieties(want)
	if not vs.is_empty() and not vs.has(f["variety"]):
		return false
	return int(want.get("stars", 0)) == 0 or int(f["stars"]) == int(want["stars"])


## The varieties an auto-stock setting takes ([] = any). Older saves had one "variety".
static func auto_varieties(want: Dictionary) -> Array:
	if want.has("varieties"):
		return want["varieties"]
	return [] if String(want.get("variety", "")) == "" else [want["variety"]]


## Showroom display tanks with no grown fish for sale.
## Tanks with a problem (sick fish, bad water, cracked), worst first.
func issue_tanks() -> Array:
	var out := objects().filter(func(o): return o is Tank and o.issue != "")
	out.sort_custom(func(a, b): return a.issue_days > b.issue_days)
	return out


func empty_show_tanks() -> Array:
	return objects().filter(func(o): return o is Tank and o.room() == "show" and o.def["kind"] == "tank" and not o.is_showfish() and not o.has_for_sale())


## Whether `f` is your only grown fish of its species, variety and sex at ASK_STARS or better
## (storage, every tank and the show entry).
func only_top_of_kind(f: Dictionary) -> bool:
	var all: Array = Game.fish_storage.duplicate()
	for o in objects():
		if o is Tank:
			all.append_array(o.fish)
	if not Game.show_entry.is_empty():
		all.append(Game.show_entry)
	for g in all:
		if int(g["id"]) != int(f["id"]) and g["species"] == f["species"] and g["variety"] == f["variety"] \
				and g.get("sex", "m") == f.get("sex", "m") and FishData.is_adult(g) and int(g["stars"]) >= Game.ASK_STARS:
			return false
	return true


## "Fill all": top up every showroom display tank. Tanks with auto-stock use their setting;
## the rest take any grown fish. New varieties, show winners and Keep fish stay in the back.
func fill_all_showroom() -> int:
	var n := 0
	for o in objects():
		if not (o is Tank and o.room() == "show" and o.def["kind"] == "tank") or o.is_showfish():
			continue
		var was: Dictionary = o.auto_stock
		if was.is_empty():
			o.auto_stock = {"species": "*", "varieties": [], "stars": 0}
		n += auto_stock(o)
		o.auto_stock = was
	return n


## Why "Fill all" moved nothing: [new varieties held back, other grown fish for sale] in
## storage and the holding tanks stocking takes from.
func fill_blockers() -> Array:
	var held := 0
	var grown := 0
	var reserved := Game.show_reserved_id()
	var all: Array = Game.fish_storage.filter(func(f): return int(f["id"]) != reserved)
	for h in open_holding_tanks():
		all.append_array(h.fish)
	for f in all:
		if not Data.FishData.is_adult(f) or not Data.for_sale(f):
			continue
		if f.get("new_find", false) and Game.abs_day - int(f.get("found_day", -99)) < NEW_FIND_DAYS:
			held += 1
		else:
			grown += 1
	return [held, grown]


## Every morning (fry have grown up, fish have arrived) each auto-stock tank is topped up.
## Then, every few days, a nudge if showroom tanks sit empty while grown fish wait in the back.
func _auto_stock_all() -> void:
	var moved := 0
	var into: Array = []
	for o in objects():
		if o is Tank and not o.auto_stock.is_empty():
			var n := auto_stock(o)
			if n > 0:
				moved += n
				into.append(o.display_name())
	if moved > 0 and not Game.autoplay:
		Game.notify.emit("Auto-stock moved %d fish from the back into %s" % [moved,
			into[0] if into.size() == 1 else "%d display tanks" % into.size()])
	# Empty showroom tanks now show on screen all the time (the alerts box, see hud.gd).


func holding_tanks() -> Array:
	return objects().filter(func(o): return o is Tank and o.is_holding())


## Holding tanks that stocking may take from (not the Order Tank).
func open_holding_tanks() -> Array:
	return objects().filter(func(o): return o is Tank and o.is_holding() and not o.is_locked())


## Fry of a variety you'd never bred before go into a New Variety Tank (if you have one with
## room), where they stay until you move them.
func house_new_finds(fry: Array) -> int:
	var tanks: Array = objects().filter(func(o): return o is Tank and o.is_finds())
	if tanks.is_empty():
		return 0
	var moved := {}
	for f in fry:
		if not f.get("new_find", false) or int(f.get("found_day", -1)) != Game.abs_day:
			continue
		for t in tanks:
			if t.fish.size() < t.capacity():
				var got: Dictionary = Game.take_stored_fish(int(f["id"]))
				if got.is_empty():
					break
				if t.add_fish(got):
					moved[t] = int(moved.get(t, 0)) + 1
				else:
					Game.store_fish(got)
				break
	for t in moved:
		Game.notify.emit("%d new-variety fry moved to the %s" % [moved[t], t.display_name()])
	if not moved.is_empty():
		objects_changed()
		Game.fish_changed.emit()
	var n := 0
	for t in moved:
		n += int(moved[t])
	return n


## New 4- and 5-star fry go into a Top Stars Tank (if you have one with room), where they
## stay until you move them, so they never get sold. Returns how many moved.
func house_top_fry(fry: Array) -> int:
	var tanks: Array = objects().filter(func(o): return o is Tank and o.is_top())
	if tanks.is_empty():
		return 0
	var n := 0
	for f in fry:
		if int(f.get("stars", 0)) < 4:
			continue
		for t in tanks:
			if t.fish.size() < t.capacity():
				var got: Dictionary = Game.take_stored_fish(int(f["id"]))
				if got.is_empty():
					break  # already gone (to the New Variety Tank)
				if t.add_fish(got):
					n += 1
				else:
					Game.store_fish(got)
				break
	if n > 0:
		Game.add_log("fish", "%d top-star fry moved to your Keep Tank for top stars" % n)
		objects_changed()
		Game.fish_changed.emit()
	return n


func order_tanks() -> Array:
	return objects().filter(func(o): return o is Tank and o.is_order())


## Room left in the holding tanks, after fish already on order.
func holding_space() -> int:
	var n := 0
	for t in holding_tanks():
		n += t.capacity() - t.fish.size()
	return n - Game.fish_on_order()


## The Hall of Fame's prestige: its fish (stars, ribbons) and the trophies on show.
func hall_prestige() -> int:
	var p := 0
	for o in objects():
		if o is Tank and o.room() == "hall":
			p += o.hall_prestige()
		elif o is TrophyCase or o is BowlShelf:
			# Trophy cabinets and bowl shelves count in the showroom as well as the Hall.
			p += o.prestige()
		elif o.def["kind"] == "pedestal":
			p += Data.PEDESTAL_PRESTIGE
	return p


## How keen customers are on each species: 1 each, plus 1 per trophy or retired fish of that
## species on display, and 0.5 per fish in a Hall of Fame tank.
func species_interest() -> Dictionary:
	var w := {}
	for s in Data.SPECIES:
		w[s] = 1.0
	for o in objects():
		if o is TrophyCase:
			for a in o.awards:
				if w.has(a.get("species", "")):
					w[a["species"]] += 1.0
		elif o is BowlShelf:
			for f in o.retired:
				w[f["species"]] += 1.0
		elif o is Tank and o.is_showfish() and o.room() != "back":
			for f in o.fish:
				w[f["species"]] += 1.0
		elif o is Tank and o.in_hall():
			for f in o.fish:
				w[f["species"]] += 0.5
	return w


## Bowl shelves in the Hall of Fame with a free bowl.
func free_bowls() -> int:
	var n := 0
	for o in objects():
		if o is BowlShelf:
			n += o.capacity() - o.retired.size()
	return n


## Retire a prize-winning fish (from storage or a tank) to a bowl in the Hall of Fame.
## It never comes back out. Returns false if it can't.
func retire_fish(id: int) -> bool:
	var shelf: Node = null
	for o in objects():
		if o is BowlShelf and o.has_room():
			shelf = o
			break
	if shelf == null:
		return false
	var f: Dictionary = Game.take_stored_fish(id)
	if f.is_empty():
		for o in objects():
			if o is Tank and o.fish.any(func(x): return int(x["id"]) == id):
				f = o.remove_fish(id)
				break
	if f.is_empty() or not Game.can_retire(f):
		if not f.is_empty():
			Game.store_fish(f)
		return false
	f["retired_day"] = Game.abs_day
	Game.totals["retired"] = int(Game.totals.get("retired", 0)) + 1
	shelf.add_retired(f)
	Game.notify.emit("%s retired to the Hall of Fame" % _fish_name(f))
	Game.fish_changed.emit()
	return true


## Move a retired fish off its shelf into the archive (a record kept in the Fish panel).
func archive_fish(id: int) -> void:
	for o in objects():
		if o is BowlShelf:
			var f: Dictionary = o.take_retired(id)
			if not f.is_empty():
				f["archived_day"] = Game.abs_day
				Game.retired_archive.append(f)
				Game.notify.emit("%s archived" % _fish_name(f))
				Game.fish_changed.emit()
				return


func _fish_name(f: Dictionary) -> String:
	return Data.FishData.full_name(f, Data.SPECIES[f["species"]]["name"])


## Extra customers the Hall of Fame draws: up to +50% (at 150 prestige).
func customer_cap() -> int:
	var cap := MAX_CUSTOMERS_BIG if not Game.owned_plots.is_empty() else MAX_CUSTOMERS
	return int(cap * 1.5) if float(Game.rule("traffic_mult", 1.0)) > 1.0 else cap


## Extra customers your Show Tanks draw (outside the back room): up to +25%.
func show_bonus() -> float:
	var p := 0
	for t in show_tanks():
		p += t.show_prestige()
	return minf(p, 100.0) / 400.0


func show_tanks() -> Array:
	return objects().filter(func(o): return o is Tank and o.is_showfish())


## A fish anywhere you keep fish: [fish, tank or null for storage], or [].
func find_fish(id: int) -> Array:
	for f in Game.fish_storage:
		if int(f["id"]) == id:
			return [f, null]
	for o in objects():
		if o is Tank:
			for f in o.fish:
				if int(f["id"]) == id:
					return [f, o]
	return []


## The Show Tank fish of this species with the highest show score: [fish, tank], or [].
func show_fish_of(species: String) -> Array:
	var best: Array = []
	for t in show_tanks():
		for f in t.fish:
			if f["species"] == species and (best.is_empty() or Game.show_score(f) > Game.show_score(best[0])):
				best = [f, t]
	return best


## A fry must beat the Show Tank fish of its species by this many show points to be offered.
const SHOW_OFFER_GAIN := 3


## New fry: the best of each species with a show score at the rivals' level is offered a
## place in a Show Tank, if it has room for that species or would beat the one already there
## by SHOW_OFFER_GAIN points or more.
func offer_show_fry(fry: Array) -> int:
	var tanks := show_tanks()
	if tanks.is_empty() or Game.autoplay:
		return 0
	var bar := Game.rival_strength()
	var best := {}
	for f in fry:
		var s := Game.show_score(f)
		if s >= bar and (not best.has(f["species"]) or s > Game.show_score(best[f["species"]])):
			best[f["species"]] = f
	var n := 0
	for sp in best:
		var f: Dictionary = best[sp]
		if find_fish(int(f["id"])).is_empty():
			continue
		var cur := show_fish_of(sp)
		if not cur.is_empty() and roundi(Game.show_score(f)) - roundi(Game.show_score(cur[0])) < SHOW_OFFER_GAIN:
			continue
		if cur.is_empty() and not tanks.any(func(t): return t.fish.size() < t.capacity()):
			continue
		Game.add_log("fish", "%s (show score %d) was born good enough for the Show Tank" % [Data.fish_label(f), int(round(Game.show_score(f)))])
		Game.show_fry_offer.emit({"fish": f, "old": {} if cur.is_empty() else cur[0], "bar": bar})
		n += 1
	return n


## Yes to a Show Tank offer: the new fish goes in (kept off sale). If it replaces `old_id`,
## that one retires to the Hall of Fame (`retire_old`) or goes to storage, kept off sale.
## Returns what happened, or "" if the new fish is gone.
func accept_show_fry(id: int, old_id: int = -1, retire_old: bool = false) -> String:
	var found := find_fish(id)
	if found.is_empty():
		return ""
	var into: Node = null
	var old_note := ""
	if old_id >= 0:
		var of := find_fish(old_id)
		if not of.is_empty() and of[1] != null and of[1].is_showfish():
			into = of[1]
			var old: Dictionary = into.remove_fish(old_id)
			old["keep"] = true
			Game.store_fish(old)
			if retire_old and retire_fish(old_id):
				old_note = "; %s retired to the Hall of Fame" % Data.fish_label(old)
			else:
				old_note = "; %s went to storage (kept off sale)" % Data.fish_label(old)
	if into == null:
		for t in show_tanks():
			if t.fish.size() < t.capacity():
				into = t
				break
	if into == null:
		return ""
	var got: Dictionary = Game.take_stored_fish(id) if found[1] == null else found[1].remove_fish(id)
	if got.is_empty():
		return ""
	got["keep"] = true
	if not into.add_fish(got):
		Game.store_fish(got)
		return ""
	var msg := "%s went into %s%s" % [Data.fish_label(got), into.display_name(), old_note]
	Game.add_log("fish", msg)
	objects_changed()
	Game.fish_changed.emit()
	return msg


func hall_bonus() -> float:
	return minf(hall_prestige(), 150.0) / 300.0


## Things in the Hall of Fame worth a look (tanks with fish, cabinets with trophies).
func hall_sights() -> Array:
	return objects().filter(func(o): return (o.room() == "hall" and o is Tank and not o.fish.is_empty()) or (o is TrophyCase and not o.awards.is_empty()) or (o is BowlShelf and not o.retired.is_empty()))


## Hand out the trophies to the cabinets, best first (Grand Show golds, then golds, ...).
func _refresh_trophies() -> void:
	var list := Game.awards.duplicate()
	list.sort_custom(func(a, b): return TrophyCase.award_prestige(a) > TrophyCase.award_prestige(b))
	var i := 0
	for o in objects():
		if o is TrophyCase:
			o.show_awards(list.slice(i, i + TrophyCase.PER_CASE))
			i += TrophyCase.PER_CASE


## Sum of tank appeal in the showroom, which word of mouth carries down the street.
func showroom_appeal() -> float:
	var a := 0.0
	for obj in objects():
		if obj is Tank and obj.room() == "show" and not obj.is_breeding():
			a += obj.appeal()
	return a


func _spawn_customer() -> void:
	var c := Customer.new()
	_customer_seed += 1
	c.position = L.STREET_SPOT + Vector3(randf_range(-5.0, 5.0), 0, 0)
	c.setup(self, _customer_seed * 92821 + randi() % 1000)
	customers_root.add_child(c)


# --- Objects --------------------------------------------------------------------------

func objects() -> Array:
	var out: Array = []
	for c in objects_root.get_children():
		if c is Placeable and not c.is_queued_for_deletion():
			out.append(c)
	return out


func make_object(id: String, ghost: bool = false) -> Node3D:
	var kind: String = Data.ITEMS[id]["kind"]
	var obj: Node3D
	if kind == "tank" or kind == "breeding":
		obj = Tank.new()
	elif kind == "shelf":
		obj = Shelf.new()
	elif kind == "holding":
		obj = Tank.new()
	elif kind == "trophies":
		obj = TrophyCase.new()
	elif kind == "bowls":
		obj = BowlShelf.new()
	elif kind == "pool":
		obj = StoragePool.new()
	else:
		obj = Placeable.new()
	obj.world = self
	obj.setup(id, ghost)
	return obj


func place(id: String, pos: Vector3, rot: int = 0) -> Node3D:
	var obj := make_object(id)
	obj.position = pos
	obj.set_rot(rot)
	if obj is Tank:
		obj.set_number(next_tank_number())
	objects_root.add_child(obj)
	# Display tanks start with auto-stock off: you choose what each one is topped up with.
	objects_changed()
	return obj


## The lowest tank number not in use (a sold tank's number gets reused).
func next_tank_number() -> int:
	var used := {}
	for o in objects():
		if o is Tank:
			used[o.number] = true
	var n := 1
	while used.has(n):
		n += 1
	return n


func sell(obj: Node3D) -> void:
	if obj == null or not is_instance_valid(obj):
		return
	if obj.def["kind"] == "counter" and _count_kind("counter") <= 1:
		Game.notify.emit("You need at least one till counter")
		return
	if obj is BowlShelf and not obj.retired.is_empty():
		Game.notify.emit("Archive its retired fish first: they can't leave their bowls")
		return
	obj.on_removed()
	Game.add_log("build", "Sold %s for $%d" % [obj.display_name(), obj.refund()])
	Game.earn(obj.refund(), "refunds")
	if tool.selected == obj:
		tool.select(null)
	obj.queue_free()
	objects_changed.call_deferred()


func _count_kind(kind: String) -> int:
	var n := 0
	for o in objects():
		if o.def["kind"] == kind:
			n += 1
	return n


## Something was built, moved or removed: rebake where people can walk.
func objects_changed() -> void:
	_count_showcases()
	for o in objects():
		if o is Tank:
			o.refresh_tags()
	_refresh_trophies.call_deferred()
	building.refresh_awards.call_deferred()  # awards make way for furniture against the walls
	if not _rebake_pending:
		_rebake_pending = true
		rebake.call_deferred()


func rebake() -> void:
	_rebake_pending = false
	if not is_inside_tree():
		return  # the scene is being replaced (loading a save)
	nav.bake_navigation_mesh(false)
	_push_people_out()


## Anyone left standing inside furniture that was just built or moved steps out to the
## nearest free side of it (people move by position, so nothing else would shift them).
func _push_people_out() -> void:
	var solid := objects().filter(func(o): return not o.def.get("walkable", false) and o.visible)
	var people: Array = customers_root.get_children() + staff_root.get_children()
	for p in people:
		var at := Vector2(p.global_position.x, p.global_position.z)
		for o in solid:
			var r: Rect2 = o.rect()
			if not r.grow(0.05).has_point(at):
				continue
			var out := r.grow(0.35)
			var tries := [Vector2(out.position.x, at.y), Vector2(out.end.x, at.y), Vector2(at.x, out.position.y), Vector2(at.x, out.end.y)]
			tries.sort_custom(func(a, b): return a.distance_to(at) < b.distance_to(at))
			for t in tries:
				if L.indoors().has_point(t) and not solid.any(func(q): return q.rect().grow(0.05).has_point(t)):
					p.global_position = Vector3(t.x, 0.0, t.y)
					break
			break


func _count_showcases() -> void:
	var n := 0
	var upkeep := 0
	for o in objects():
		if o is Tank:
			upkeep += int(o.def.get("upkeep", 0))
			if o.showcase:
				n += 1
	Game.showcase_count = n
	Game.tank_upkeep = upkeep


## Can item `id` go at `r` (floor rectangle), turned `rot` quarter turns? {"ok": bool, "why": String}
## With rot -1 the front isn't checked.
func can_place(id: String, r: Rect2, ignore: Node, rot: int = -1) -> Dictionary:
	var def: Dictionary = Data.ITEMS[id]
	var room := ""
	for candidate in def["rooms"]:
		if L.room_rect(candidate).encloses(r):
			room = candidate
	if room == "":
		var where := " or ".join(PackedStringArray(def["rooms"].map(func(x): return L.room_name(x))))
		return {"ok": false, "why": "must be inside the " + where}
	if not def.get("walkable", false):
		for z in L.door_zones():
			if z.intersects(r):
				return {"ok": false, "why": "blocks a doorway"}
	for o in objects():
		if o == ignore:
			continue
		# Rugs go under things; everything else needs its own floor.
		if def.get("walkable", false) or o.def.get("walkable", false):
			if def.get("walkable", false) and o.def.get("walkable", false) and o.rect().grow(-0.01).intersects(r):
				return {"ok": false, "why": "overlaps another rug"}
			continue
		if o.rect().grow(-0.01).intersects(r):
			return {"ok": false, "why": "something is in the way"}
	# Room to stand in front of it (where its visit point is).
	if rot >= 0 and def["kind"] in Placeable.FRONT_KINDS:
		var f: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][posmod(rot, 4)]
		var depth: float = (def["size"] as Vector2).y
		var spot := r.get_center() + f * (depth * 0.5 + 0.4)
		var blocked := not L.room_rect(room).grow(0.05).has_point(spot)
		for o in objects():
			if o != ignore and not o.def.get("walkable", false) and o.rect().has_point(spot):
				blocked = true
		if blocked:
			return {"ok": false, "why": "its front is blocked (people need to stand there)"}
	return {"ok": true}


## Appeal that decor near `p` adds to a tank there.
func decor_appeal_near(p: Vector3) -> float:
	var a := 0.0
	for o in objects():
		var kind: String = o.def["kind"]
		if kind != "decor" and kind != "rug" and kind != "pedestal":
			continue
		var d := Vector2(o.position.x - p.x, o.position.z - p.z).length()
		if d < Data.APPEAL_RADIUS:
			a += float(o.def.get("appeal", 0.0)) * (1.0 - d / Data.APPEAL_RADIUS * 0.5)
	# Show awards on the showroom wall: +3 each nearby, at most +20.
	var awards := 0.0
	for w in building.showroom_award_points:
		var d := Vector2(w.x - p.x, w.z - p.z).length()
		if d < Data.APPEAL_RADIUS:
			awards += AWARD_APPEAL * (1.0 - d / Data.APPEAL_RADIUS * 0.5)
	return a + minf(awards, 20.0)


# --- The till -------------------------------------------------------------------------

func counter() -> Node3D:
	for o in objects():
		if o.def["kind"] == "counter":
			return o
	return null


func _queue_spot(i: int) -> Vector3:
	var c := counter()
	if c == null:
		return L.DOOR_INSIDE
	var f: Vector3 = c.front()
	var side := f.cross(Vector3.UP).normalized()
	return c.visit_point() + f * (0.9 * i) + side * (0.15 * (i % 2))


## A customer with a full basket heads for the till; returns where they should stand.
func join_queue(cust: Node3D) -> Vector3:
	_till_queue.append(cust)
	return _queue_spot(_till_queue.size() - 1)


func left_till(cust: Node3D, paid: bool = false) -> void:
	if paid and _till_queue.size() > 0 and _till_queue[0] == cust:
		var who: Node3D = cashier_for(counter()) if counter() != null else null
		if who != null:
			Game.staff_xp(who.info, 0.5)
	_till_queue.erase(cust)
	for i in _till_queue.size():
		var c: Node3D = _till_queue[i]
		if is_instance_valid(c):
			c.set_queue_spot(_queue_spot(i))


## The customer at the front pays once they're standing there and a cashier is serving.
func _serve_queue() -> void:
	while not _till_queue.is_empty() and not is_instance_valid(_till_queue[0]):
		_till_queue.pop_front()
	if _till_queue.is_empty():
		return
	var front: Node3D = _till_queue[0]
	if front.state != "waiting":
		return
	var c := counter()
	var cashier: Node3D = cashier_for(c) if c != null else null
	if cashier != null and cashier.is_serving():
		front.start_paying()
	elif cashier == null and c != null and Game.rule("owner_till", false):
		front.start_paying()  # you serve them yourself


# --- Staff ------------------------------------------------------------------------------

## Make the people in the shop match Game.staff (someone hired or fired).
func _sync_staff() -> void:
	var have := {}
	for n in staff_root.get_children():
		if n.is_queued_for_deletion():
			continue
		var still := Game.staff.any(func(p): return int(p["id"]) == int(n.info["id"]))
		if still:
			have[int(n.info["id"])] = true
		else:
			n.dismiss()
	for person in Game.staff:
		if have.has(int(person["id"])):
			continue
		var st := Staff.new()
		st.name = "%s_%d" % [person["role"], person["id"]]
		st.position = break_spot() + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-0.5, 0.5))
		st.setup(self, person)
		staff_root.add_child(st)


func staff_nodes() -> Array:
	return staff_root.get_children().filter(func(n): return not n.is_queued_for_deletion())


func cashier_for(c: Node3D) -> Node3D:
	if c == null:
		return null
	var who: Variant = _cashiers.get(c.get_instance_id())
	if who == null or not is_instance_valid(who) or (who as Node).is_queued_for_deletion():
		_cashiers.erase(c.get_instance_id())
		return null
	return who


func set_cashier(c: Node3D, who: Node3D) -> void:
	_cashiers[c.get_instance_id()] = who


## Where stockers pick up boxes: by the back-room stock if there is any, else by the door.
func stockroom_spot() -> Vector3:
	for o in objects():
		if (o.item_id == "pallet" or o.item_id == "boxes") and o.room() == "back":
			return o.visit_point()
	return Vector3(L.DIVIDER_DOOR_X + L.BAY * 0.5, 0, L.DIVIDER_Z + 1.6)


## Where staff wait with nothing to do: by the back-room desk if there is one.
## A random spot in the showroom for a Shop Assistant to stand.
func floor_spot() -> Vector3:
	var r := L.room_rect("show").grow(-1.5)
	return Vector3(randf_range(r.position.x, r.end.x), 0, randf_range(r.position.y, r.end.y))


func break_spot() -> Vector3:
	for o in objects():
		if o.item_id == "desk" and o.room() == "back":
			return o.visit_point()
	return Vector3(0, 0, (L.DIVIDER_Z + L.z1) * 0.5)


func float_text(p: Vector3, text: String, color: Color) -> void:
	var l := BuildUtil.label(self, text, p, 0.0045)
	l.modulate = color
	var tw := create_tween()
	tw.tween_property(l, "position", p + Vector3(0, 1.2, 0), 1.4)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tw.tween_callback(l.queue_free)


# --- The shop you start with ------------------------------------------------------------

func _starting_shop() -> void:
	# A bare shop: the till by the door, one display tank, one supply shelf, and one
	# breeding tank and a holding tank in the back room. Everything else is up to the player.
	place("counter", Vector3(5.0, 0, -5.75), 0)
	var tank := place("tank_medium", Vector3(-4.0, 0, -1.0), 2) as Tank
	var shelf := place("shelf", Vector3(10.625, 0, -2.0), 1) as Shelf
	var breeder := place("tank_breeding", Vector3(-5.5, 0, 11.75), 2) as Tank
	place("tank_holding", Vector3(-1.5, 0, 11.8), 2)  # fry grow here, ready for the showroom
	var spot = free_spot("tank_keep", "back", Vector3(2.5, 0, 11.8))
	if spot != null:
		place("tank_keep", spot, 2).set_keep_job("order")  # market deliveries arrive here and wait for you

	# Stock: guppies to sell, a pair to breed, a goldfish pair waiting in storage.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 5:
		tank.add_fish(Game.new_fish("guppy", rng.randi_range(1, 3)))
	# Red x yellow guppies can make Orange.
	breeder.add_fish(Game.new_fish("guppy", 3, "red", "m"))
	breeder.add_fish(Game.new_fish("guppy", 2, "yellow", "f"))
	breeder.add_fish(Game.new_fish("guppy", 2, "red", "f"))
	for spec in [["goldfish", "comet", "m"], ["goldfish", "fantail", "f"]]:
		Game.fish_storage.append(Game.new_fish(spec[0], 2, spec[1], spec[2]))
	Game.stockroom = {"food": 24, "conditioner": 12, "gravel": 6, "plants": 10, "filter": 4, "net": 12}
	# Auto-buy is on for the everyday supplies (Order > Supplies to change it; gifts are up to you).
	Game.auto_restock = {"food": 24, "conditioner": 12, "gravel": 8, "plants": 8, "filter": 6, "net": 12}
	shelf.set_product("food", 0)
	shelf.set_product("conditioner", 1)
	shelf.set_product("plants", 2)
	shelf.fill_now()
	# Two people to start with: someone on the till and someone to fill the shelf.
	Game.hire("cashier")
	Game.hire("stocker")
	_count_showcases()


# --- Screenshot mode: godot --path . -- --screenshot=res://screenshots/x.png [--wait=8] ---

func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_shoot.call_deferred(arg.substr(13))


func _shoot(path: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--load") and not Game.has_meta("did_load"):
		Game.set_meta("did_load", true)
		load_game()
		return
	var start := "none"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--start="):
			start = arg.substr(8)
	var challenge := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--challenge="):
			challenge = arg.substr(12)
	if challenge != "" and not Game.has_meta("did_load"):
		Game.choose_challenge(challenge)
		Game.challenge_over.connect(func(won): print("CHALLENGE %s %s day %d" % [challenge, "WON" if won else "FAILED", Game.abs_day]))
	elif start != "menu" and not Game.has_meta("did_load"):
		Game.choose_start(start)
	var wait := 10.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wait="):
			wait = float(arg.substr(7))
		elif arg == "--fast" or arg == "--smart":
			Game.set_speed(3)
			Game.autoplay = true
			Game.day_passed.connect(_smart_player if arg == "--smart" else _test_player)
			Game.notify.connect(func(t): if t.contains("old age") or t.contains("getting old") or t.contains("trophy") or t.contains("Reputation") or t.contains("stopped breeding"): print("NOTE day=", Game.abs_day, " ", t))
			Game.month_ended.connect(func(r): print("REPORT ", r["title"], " cust=", r["customers"], " happy=", r["happy"], "/", r["unhappy"], " gaveup=", r["gave_up"], " fish=", r["fish_sold"], " items=", r["items_sold"], " income=", r["income"], " exp=", r["expenses"], " profit=", r["profit"], " bal=", r["balance"], " debt=", r["debt"], " bred=", r["fish_bred"], " book=", Game.discovered, " stars=", Game.stars_earned, " ach=", Game.achievements_done.size(), " shows=", Game.totals["shows_won"]))
		elif arg.begins_with("--cam="):
			var v := arg.substr(6).split(",")
			rig.look_at_point(Vector3(float(v[0]), 0, float(v[1])), float(v[2]), float(v[3]))
		elif arg == "--forecast":
			await get_tree().process_frame
			if tool.selected != null:
				hud._breeding_forecast(tool.selected)
		elif arg == "--hall" or arg == "--hall-east":
			# Test only: buy the Hall of Fame and fill it (then the east wing, to check it moves).
			Game.money += 40000
			Game.buy_plot("hall")
			var h := L.hall()
			var t := place("tank_large", Vector3(h.get_center().x, 0, h.position.y + 0.75), 0) as Tank
			for i in 6:
				var f := Game.new_fish("goldfish", 4 + i % 2, ["ranchu", "oranda", "lionhead", "celestial", "pearlscale", "bubble_eye"][i])
				f["ribbon"] = i % 3
				t.add_fish(f)
			for i in 7:
				Game.awards.append({"title": "Grand Show" if i == 0 else "Fish Show %d" % i, "place": 1 + i % 3, "grand": i == 0, "day": 14 * (i + 1),
					"fish": "Test fish", "species": ["goldfish", "guppy", "betta"][i % 3]})
			place("trophy_case", Vector3(h.get_center().x - 1.5, 0, h.end.y - 0.5), 2)
			place("trophy_case", Vector3(h.get_center().x + 1.5, 0, h.end.y - 0.5), 2)
			place("plant", Vector3(h.end.x - 0.6, 0, h.position.y + 0.6), 0)
			place("bowl_shelf", Vector3(h.end.x - 0.4, 0, h.get_center().y), 1)
			place("tank_medium", Vector3(h.position.x + 0.6, 0, h.end.y - 1.4), 3)
			for i in 3:
				var w := Game.new_fish(["guppy", "goldfish", "goldfish"][i], 5, ["sunset", "oranda", "ranchu"][i])
				w["ribbon"] = 2
				Game.store_fish(w)
				retire_fish(int(w["id"]))
			var winner := Game.new_fish("guppy", 5, "koi")
			winner["ribbon"] = 1
			Game.store_fish(winner)
			Game.awards_changed.emit()
			if arg == "--hall-east":
				Game.buy_plot("east")
			print("HALL prestige=", hall_prestige(), " bonus=", hall_bonus(), " rect=", L.hall(), " tank_room=", t.room())
		elif arg.begins_with("--order-fish="):
			for i in int(arg.substr(13)):
				Game.order_fish("guppy", "red", "m" if i % 2 == 0 else "f", 2)
			Game.notify.connect(func(t): print("NOTE ", t))
		elif arg.begins_with("--test-awards="):
			for i in int(arg.substr(14)):
				Game.awards.append({"title": "Fish Show %d" % i, "place": 1 + i % 3, "grand": i % 5 == 0, "day": 14 * (i + 1),
					"fish": "Test fish", "species": ["goldfish", "guppy", "betta", "neon"][i % 4]})
			Game.awards_changed.emit()
			print("AWARDS showroom=", building.showroom_award_points.size(), " appeal_near_tank=", int(decor_appeal_near(Vector3(-4, 0, -1))))
		elif arg == "--award-click":
			# Test only: click the first award on a wall, as the player would.
			for i in 4:
				await get_tree().physics_frame
			for n in building._award_nodes:
				if n.is_visible_in_tree():
					var at: Vector2 = rig.camera.unproject_position(n.global_position)
					var got: Dictionary = tool._pick_award(at)
					print("CLICK at ", at, " -> ", got.get("title", "nothing"), " place ", got.get("place", 0))
					if not got.is_empty():
						hud.show_award(got)
					break
		elif arg.begins_with("--award-pop="):
			var which := int(arg.substr(12))
			var a: Dictionary = [{"title": "Grand Show 4", "place": 1, "grand": true, "day": 112, "fish": "Orange Guppy", "species": "guppy"},
				{"title": "Fish Show 7: Guppy class", "place": 1, "grand": false, "day": 98, "fish": "Sunset Guppy", "species": "guppy"},
				{"title": "Fish Show 9", "place": 2, "grand": false, "day": 126, "fish": "Ryukin Goldfish", "species": "goldfish"}][which]
			hud.show_award.call_deferred(a)
		elif arg.begins_with("--retire-demo="):
			# Test only (after --hall): 0 a winner's close-up, 1 the retire question,
			# 2 a retired fish's close-up, 3 the bowl shelf selected, 4 the Fish panel's Retired tab.
			await get_tree().process_frame
			var which := int(arg.substr(14))
			var shelf: Node = objects().filter(func(o): return o is BowlShelf)[0]
			match which:
				0:
					hud._fish_details(int(Game.fish_storage.back()["id"]))
				1:
					hud._confirm_retire(int(Game.fish_storage.back()["id"]))
				2:
					hud._fish_details(int(shelf.retired[0]["id"]))
				3:
					tool.select(shelf)
				4:
					hud._fish_tab = "Retired"
					hud._open("fish")
				5:  # a winner in a display tank (kept back from sale)
					var t: Tank = objects().filter(func(o): return o is Tank and o.room() == "show" and not o.is_breeding())[0]
					var f: Dictionary = Game.take_stored_fish(int(Game.fish_storage.back()["id"]))
					t.add_fish(f)
					hud._fish_details(int(f["id"]))
		elif arg.begins_with("--species-demo="):
			# Test only: a large showroom tank with one of every variety of a species, all discovered.
			await get_tree().process_frame
			Game.money += 5000
			var dsp := arg.substr(15)
			var bt := place("tank_large", Vector3(-4, 0, 3), 0) as Tank
			for v in Data.FishData.VARIETIES[dsp]:
				if bt.fish.size() < bt.capacity():
					bt.add_fish(Game.new_fish(dsp, 4, v))
				if not Game.discovered.has(dsp + ":" + v):
					Game.discovered.append(dsp + ":" + v)
			hud._fish_tab = "Breeding book"
		elif arg == "--clip-test":
			await get_tree().process_frame
			_clip_test()
		elif arg == "--people-test":
			_people_test.call_deferred()
		elif arg == "--input-test":
			_input_test.call_deferred()
		elif arg == "--steps-min":
			Game.steps_minimized = true
		elif arg == "--edit":
			tool.toggle_edit(true)
		elif arg == "--fishpop":
			await get_tree().process_frame
			if not Game.fish_storage.is_empty():
				hud._fish_details(int(Game.fish_storage[0]["id"]))
		elif arg.begins_with("--buy="):
			Game.money += 50000
			for plot in arg.substr(6).split(","):
				Game.buy_plot(plot)
		elif arg.begins_with("--panel="):
			var pv := arg.substr(8).split(":")
			if pv.size() > 1:
				hud._order_tab = pv[1]
			hud._open.call_deferred(pv[0])
		elif arg.begins_with("--fishview="):
			# Test hook: --fishview=<tab>:<stat>, e.g. "Best fish:size" or "Storage:fins".
			var fv := arg.substr(11).split(":")
			hud._fish_tab = fv[0]
			if fv.size() > 1:
				hud._best_rank = fv[1]
				hud._flt.sort = fv[1]
		elif arg.begins_with("--hire="):
			for role in arg.substr(7).split(","):
				Game.hire(role)
		elif arg.begins_with("--build="):  # testing: build these items wherever they fit
			Game.money += 50000
			for id in arg.substr(8).split(","):
				var room: String = Data.ITEMS[id]["rooms"][0]
				_build_free(id, room)
		elif arg.begins_with("--themes"):  # testing: a theme in each showroom tank
			Game.money += 5000
			var ths: Array = Data.TANK_THEMES.keys().slice(1)
			var ti := 0
			for o in objects():
				if o is Tank and o.room() == "show":
					o.set_theme(ths[ti % ths.size()])
					ti += 1
		elif arg.begins_with("--branch="):  # testing: buy a branch, staff it and stock it
			Game.money += 30000
			Game.buy_branch(arg.substr(9))
			var bi := Game.branches.size() - 1
			Game.branch_hire(bi, "cashier", 1)
			Game.branch_hire(bi, "stocker", 1)
			var fish_list: Array = []
			for k in 30:
				fish_list.append(Game.new_fish(["guppy", "goldfish", "betta"][k % 3], 1 + k % 3))
			Game.branch_receive(bi, fish_list)
		elif arg.begins_with("--heat="):
			# Test only: --heat=all|browse|walk|wait[,last] turns the heatmap on.
			var hv := arg.substr(7).split(",")
			hud.toggle_heat()
			hud.set_heat({"walk": Heatmap.WALK, "browse": Heatmap.BROWSE, "wait": Heatmap.WAIT}.get(hv[0], Heatmap.ALL), hv.size() > 1)
		elif arg.begins_with("--place="):
			_side_demo_place.call_deferred(arg.substr(8))
		elif arg.begins_with("--open="):
			hud._open(arg.substr(7))
		elif arg.begins_with("--filter="):
			# Test only: --filter=species[,stars], e.g. --filter=guppy,3
			var fv := arg.substr(9).split(",")
			hud._flt.species = fv[0]
			if fv.size() > 1:
				hud._flt.stars = int(fv[1])
		elif arg.begins_with("--sale="):
			# Test only: --sale=key,pct puts a species (or p:product) on sale.
			var sv := arg.substr(7).split(",")
			Game.set_sale(sv[0], int(sv[1]))
			objects_changed()
		elif arg.begins_with("--auto-buy="):
			# Test only: --auto-buy=product,level turns on auto-buy (and prints what it does).
			var av := arg.substr(11).split(",")
			Game.auto_restock[av[0]] = int(av[1])
			Game.notify.connect(func(t): if t.begins_with("Ordered") or t.begins_with("Auto-buy"): print("AUTOBUY day=", Game.abs_day, " stock=", Game.stockroom.get(av[0], 0), " ", t))
		elif arg == "--auto-shelf":
			# Test only: put every slot of the first shelf on Auto (with gifts in the stockroom)
			# and print what it holds each day.
			for id in Data.PRODUCTS:
				if Data.PRODUCTS[id].get("gift", false):
					Game.stockroom[id] = 30
			for o in objects():
				if o is Shelf:
					for i in o.slot_count():
						o.set_product("", i)
					Game.day_passed.connect(func(): print("SHELF day=", Game.abs_day, " ", o.slots, " stockroom=", Game.stockroom))
					break
		elif arg.begins_with("--auto-stock="):
			# Test only: --auto-stock=species[,variety[,stars]] on the first display tank.
			var sv := arg.substr(13).split(",")
			for o in objects():
				if o is Tank and o.def.get("kind", "") == "tank":
					o.auto_stock = {"species": sv[0], "variety": sv[1] if sv.size() > 1 else "", "stars": int(sv[2]) if sv.size() > 2 else 0}
					print("AUTOSTOCK set ", o.auto_stock, " fish=", o.fish.size(), "/", o.capacity())
					Game.day_passed.connect(func(): print("AUTOSTOCK day=", Game.abs_day, " fish=", o.fish.size(), "/", o.capacity(), " ", o.fish.map(func(f): return "%s%d" % [f["variety"], int(f["stars"])])))
					break
		elif arg == "--auto-open":
			hud._auto_open = true  # test only: auto-stock variety list unfolded
		elif arg == "--labels-off":
			# Test only: hide the name labels as the top bar's button does.
			hud._toggle_labels()
			print("LABELS on=", labels_on, " mask2=", rig.camera.get_cull_mask_value(BuildUtil.LABEL_LAYER))
		elif arg.begins_with("--select-tank="):
			# Test only: select the first tank of this kind (tank, breeding, holding).
			for o in objects():
				if o is Tank and o.def.get("kind", "") == arg.substr(14):
					tool.select(o)
					break
		elif arg.begins_with("--select="):
			var v := arg.substr(9).split(",")
			for o in objects():
				if o.rect().has_point(Vector2(float(v[0]), float(v[1]))):
					tool.select(o)
	await get_tree().create_timer(wait).timeout
	if args.has("--save"):
		save_game()
	if args.has("--finds-test"):
		# Test only: build a New Variety Tank, then hatch a brood until a new variety turns up.
		var ft = _build_free("tank_keep", "back")
		ft.set_keep_job("finds")
		var bt: Node = null
		for o in objects():
			if o is Tank and o.def["kind"] == "breeding" and o.fish.size() >= 2:
				bt = o
				break
		if ft != null and bt != null:
			for i in 12:
				bt.breed_days = bt.breed_every() - 1
				bt._on_day()
				if not ft.fish.is_empty():
					break
			print("FINDS TEST: finds tank #", ft.number, " holds ", ft.fish.map(func(f): return f["variety"]), " discovered ", Game.discovered)
			if args.has("--finds-select-bt"):
				tool.select(bt)
			elif args.has("--finds-select"):
				tool.select(ft)
			else:
				hud._open("notices")
			await get_tree().process_frame
			await get_tree().process_frame
	if args.has("--variety-notice"):
		# Test only: pretend a new variety was just bred (the first stored fish), then open Notices.
		if not Game.fish_storage.is_empty():
			Game.notify.emit("New variety bred: test fish! (+$40) Open Notices (N) to find it.")
			Game.notices[-1]["fish"] = int(Game.fish_storage[0]["id"])
		hud._open("notices")
	for a in args:
		if String(a).begins_with("--music-record="):
			# Test only: record the music bus for N seconds to a WAV next to the screenshot.
			var secs := float(String(a).substr(15))
			var rec := AudioEffectRecord.new()
			AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), rec)
			rec.set_recording_active(true)
			await get_tree().create_timer(secs).timeout
			rec.set_recording_active(false)
			var wav := rec.get_recording()
			var out := path.get_basename() + ".wav"
			wav.save_to_wav(out)
			print("MUSIC saved ", out, " ", wav.get_length(), "s")
	if args.has("--show-test"):
		# Test only: enter a 5-star fish in six regular shows and print what each win gave.
		for i in 6:
			Game.show_number = 1
			Game.show_entry = Game.new_fish("guppy", 5 if i < 5 else 1, "normal")
			var eid := int(Game.show_entry["id"])
			Game._run_show()
			print("SHOW place=", Game.last_show["place"], " prize=", Game.last_show["prize"])
			for f in Game.fish_storage:
				if int(f["id"]) == eid:
					print("  entry back home, for sale: ", Data.for_sale(f), ", auto-stockable: ", auto_stock_match(f, {"species": "*"}))
			print("  storage now ", Game.fish_storage.size(), ", last two: ", Game.fish_storage.slice(-2).map(func(f): return Game.fish_label(f)))
		await get_tree().process_frame
	if args.has("--show-home-test"):
		# Test only: enter a fish from a Top Stars Tank and one from a Star Breeding Tank (which
		# refills while it's away), run the shows, and print where each went.
		Game.money += 5000
		var tt = _build_free("tank_keep", "back")
		tt.set_keep_job("top")
		var st = _build_free("tank_star", "back")
		st.star_want = {"species": "guppy", "variety": "", "stars": 3}
		for spec in [[tt, "m", 5], [st, "m", 5], [st, "f", 4]]:
			var nf: Dictionary = Game.new_fish("guppy", spec[2], "normal", spec[1])
			nf["age"] = 10
			spec[0].add_fish(nf)
		for spec in [["m", 3]]:
			var sf: Dictionary = Game.new_fish("guppy", spec[1], "normal", spec[0])
			sf["age"] = 10
			Game.store_fish(sf)
		for src in [tt, st]:
			var fid := int(src.fish[0]["id"])
			Game.show_number = 1
			Game.enter_show(src.remove_fish(fid), src.number)
			if src == st:
				st.star_fill(false)
				print("  star tank refilled while away: ", st.fish.size(), " fish")
			Game._run_show()
			var where := "storage" if Game.fish_storage.any(func(x): return int(x["id"]) == fid) else ""
			for o in objects():
				if o is Tank and o.fish.any(func(x): return int(x["id"]) == fid):
					where = o.display_name()
			print("SHOWHOME from ", src.display_name(), " -> ", where, " (result says ", Game.last_show.get("home", "?"), ")")
		await get_tree().process_frame
	if args.has("--hall-fry-test"):
		# Test only: fry and an adult in a Hall of Fame tank, then three days pass.
		Game.money += 20000
		Game.buy_plot("hall")
		await get_tree().process_frame
		var ht = _build_free("tank_small", "hall")
		var fry: Dictionary = Game.new_fish("guppy", 3, "normal")
		fry["age"] = 0
		var old: Dictionary = Game.new_fish("guppy", 3, "normal")
		old["age"] = 50
		print("HALLFRY tank in hall: ", ht != null and ht.in_hall(), ", added: ", ht.add_fish(fry), ht.add_fish(old))
		for d in 3:
			ht._on_day()
		print("HALLFRY fry age ", fry["age"], " adult: ", Data.FishData.is_adult(fry), "; old fish age ", old["age"])
		await get_tree().process_frame
	if args.has("--music-menu"):
		# Test only: switch the music off, open the menu.
		Music.set_on(false)
		print("MUSICMENU on=", Music.is_on(), " bus muted=", AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
		Music.set_on(true)
		print("MUSICMENU on=", Music.is_on(), " bus muted=", AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), " db=", AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))
		hud._game_menu()
		await get_tree().process_frame
	if args.has("--mut-closeup"):
		# Test only: what the market sells (no mutations), and an albino guppy's close-up.
		for sp in Data.FishData.MARKET:
			print("MARKET ", sp, ": ", Game.market_varieties(sp).map(func(v): return Data.FishData.variety(sp, v)["kind"]))
		var mf: Dictionary = Game.new_fish("guppy", 3, "albino", "f")
		mf["age"] = 10
		Game.store_fish(mf)
		hud._fish_details(int(mf["id"]))
		await get_tree().process_frame
	for arg in args:
		if arg.begins_with("--decor-test="):
			# Test only: restyle the showroom (floor,finish,wall colour), build a medium tank
			# painted pink and a large one painted with a custom colour, and select the first.
			var dv: PackedStringArray = arg.substr(13).split(",")
			Game.money += 5000
			Game.decor["floor_show"] = dv[0]
			Game.decor["finish_show"] = dv[1]
			Game.decor["wall_show"] = dv[2]
			Game.decor["floor_back"] = dv[4] if dv.size() > 4 else "carpet_2"
			building.rebuild()
			var t1 = _build_free("tank_medium", "show")
			var t2 = _build_free("tank_large", "show")
			t1.set_paint("#e05a9a")
			t2.set_paint("#203040")
			t2.set_paint("")  # back to the usual look
			t2.set_paint("#2a9d8f")
			print("DECOR ", Game.decor, " paints ", t1.paint_color, " ", t2.paint_color, " saved: ", to_save()["objects"].map(func(e): return e.get("paint", "-")))
			await get_tree().create_timer(1.0).timeout
			if dv.size() > 3 and dv[3] == "ui":
				hud._build_cat = "Decor"
				hud._open("build")
			else:
				tool.select(t1)
			await get_tree().create_timer(0.5).timeout
	if args.has("--pool-test"):
		# Test only: a Storage Pool in the back room, 30 more fish in storage, pool selected.
		var pool = _build_free("storage_pool", "back")
		var sp := ["guppy", "goldfish", "betta", "neon", "angelfish"]
		for i in 30:
			var nf: Dictionary = Game.new_fish(sp[i % sp.size()], 1 + i % 4, FishData.commons(sp[i % sp.size()])[0], "m" if i % 2 == 0 else "f")
			nf["age"] = 20
			Game.store_fish(nf)
		print("POOL ", pool != null, " storage ", Game.fish_storage.size(), " swimmers ", pool._swim.get_child_count() if pool != null else -1)
		await get_tree().create_timer(1.0).timeout
		print("POOL swimmers now ", pool._swim.get_child_count(), " sign ", pool._sign.text)
		rig.look_at_point(pool.global_position, 9.0 if args.has("--close") else -1.0)
		tool.select(pool)
		await get_tree().create_timer(0.5).timeout
	if args.has("--star-sale-test"):
		# Test only: 2★ fish 25% off, guppies 10% off; print each display-tank fish's price.
		Game.set_sale("s:2", 25)
		Game.set_sale("guppy", 10)
		for o in objects():
			if o is Tank and not o.is_breeding() and not o.is_holding():
				for f in o.fish:
					print("STARSALE ", Data.fish_label(f), " pct ", Game.fish_sale_pct(f), " price ", o.price_of(f), " list ", Data.fish_price(f))
	if args.has("--showtank-test"):
		# Test only: a Show Tank in the showroom with a 3★ guppy (1 ribbon) and a 2★ betta
		# (1 ribbon); a bowl shelf. A 5★ betta replaces the betta (retired) in code, a 5★
		# angelfish goes in; then a 5★ guppy fry and a 5★ goldfish fry are offered on screen.
		Game.money += 5000
		var sh = _build_free("tank_showfish", "show")
		_build_free("bowl_shelf", "show")
		var mk := func(sp, stars, age, rib):
			var nf: Dictionary = Game.new_fish(sp, stars, FishData.commons(sp)[0], "m")
			nf["age"] = age
			if rib > 0:
				nf["ribbon"] = rib
			return nf
		var old_g: Dictionary = mk.call("guppy", 3, 10, 1)
		var old_b: Dictionary = mk.call("betta", 2, 10, 1)
		sh.add_fish(old_g)
		sh.add_fish(old_b)
		print("SHOWTANK bar ", Game.rival_strength(), " old guppy ", Game.show_score(old_g), " sells: ", sh.try_sell(RandomNumberGenerator.new()), " for sale: ", sh.has_for_sale())
		var new_b: Dictionary = mk.call("betta", 5, 0, 0)
		var new_a: Dictionary = mk.call("angelfish", 5, 0, 0)
		Game.store_fish(new_b)
		Game.store_fish(new_a)
		print("SHOWTANK replace+retire: ", accept_show_fry(int(new_b["id"]), int(old_b["id"]), true))
		print("SHOWTANK add: ", accept_show_fry(int(new_a["id"])))
		print("SHOWTANK tank now: ", sh.fish.map(func(x): return Data.fish_label(x) + " keep=" + str(x.get("keep", false))), " bonus ", show_bonus(), " rate ", customer_rate())
		var fg: Dictionary = mk.call("guppy", 5, 0, 0)
		var fgold: Dictionary = mk.call("goldfish", 5, 0, 0)
		var weak: Dictionary = mk.call("neon", 1, 0, 0)
		for x in [fg, fgold, weak]:
			Game.store_fish(x)
		print("SHOWTANK offers made: ", offer_show_fry([fg, fgold, weak]), " (weak neon score ", Game.show_score(weak), ")")
		for gain in [2, 3]:
			var twin: Dictionary = mk.call("guppy", 3, 0, 0)
			var tr: Dictionary = preload("res://scripts/genetics.gd").ensure_traits(old_g).duplicate()
			for k in tr:
				tr[k] = float(tr[k]) + gain
			twin["traits"] = tr
			Game.store_fish(twin)
			print("SHOWTANK guppy +", Game.show_score(twin) - Game.show_score(old_g), " offers: ", offer_show_fry([twin]))
		Game.show_number = 1
		Game._run_show()
		print("SHOWTANK show entered ", Game.last_show.get("fish_id", -1), " (old guppy ", old_g["id"], "), came home to ", Game.last_show.get("home", "?"), "; tank has it: ", sh.fish.has(old_g))
		tool.select(sh)
		await get_tree().process_frame
	if args.has("--top-move-test"):
		# Test only: a full Star Breeding Tank (3★ pair) and a 5★ male in the Top Stars Tank.
		Game.money += 5000
		var tt = _build_free("tank_keep", "back")
		tt.set_keep_job("top")
		var st = _build_free("tank_star", "back")
		st.star_want = {"species": "guppy", "variety": "", "stars": 3}
		var mk := func(sex, stars):
			var nf: Dictionary = Game.new_fish("guppy", stars, "normal", sex)
			nf["age"] = 10
			return nf
		st.add_fish(mk.call("m", 3))
		st.add_fish(mk.call("f", 3))
		var star_m: Dictionary = mk.call("m", 5)
		tt.add_fish(star_m)
		var lone: Dictionary = mk.call("f", 4)
		Game.store_fish(lone)
		print("TOPMOVE swap offered: ", not hud._swap_out(st, star_m).is_empty())
		hud._move_fish(int(star_m["id"]), st, false)
		print("TOPMOVE star tank now: ", st.fish.map(func(x): return Data.fish_label(x)), "; top tank now: ", tt.fish.map(func(x): return Data.fish_label(x)))
		# A worse fish of a different species picked by hand stays through the daily refill.
		var mine_f: Dictionary = mk.call("f", 3)
		hud._move_fish(int(st.fish.filter(func(x): return x["sex"] == "f")[0]["id"]), tt, false)
		Game.store_fish(mine_f)
		hud._move_fish(int(mine_f["id"]), st, false)
		st.star_fill(true)
		print("TOPMOVE after refill (4★ ♀ in storage): ", st.fish.map(func(x): return Data.fish_label(x) + (" pinned" if x.get("star_pin", false) else "")))
		tool.select(tt)
		await get_tree().process_frame
	if args.has("--ask-test"):
		# Test only: showroom tanks hold only 4★ guppies; shoppers come in. The first request is
		# answered yes in code, the second is left open on screen (the game pauses).
		for o in objects():
			if o is Tank and o.room() == "show" and not o.is_breeding() and not o.is_holding():
				for g in o.fish.duplicate():
					o.remove_fish(int(g["id"]))
				for i in 3:
					var nf: Dictionary = Game.new_fish("guppy", 4, "normal")
					nf["age"] = 10
					o.add_fish(nf)
		var asks := [0]
		Game.sale_asked.connect(func(req):
			asks[0] += 1
			print("ASK #", asks[0], ": ", req["name"], " $", req["price"], " in ", req["tank"].display_name(), "; game speed now ", Game.speed)
			if asks[0] == 1:
				var c = req["customer"]
				c.answer_ask.call_deferred(true)
				(func(): print("ASK yes -> basket: ", c.basket.map(func(b): return b["name"]), ", still in tank: ", req["tank"].fish.has(req["fish"]), ", speed back to ", Game.speed)).call_deferred())
		Game.set_speed(3)
		var disp: Node = null
		for o in objects():
			if o is Tank and o.room() == "show" and not o.is_breeding() and not o.is_holding():
				disp = o
				break
		for k in 2:
			var tries := 0
			while asks[0] <= k and tries < 400:
				tries += 1
				var c := Customer.new()
				c.position = disp.global_position + Vector3(0, 0, 1.2)
				c.setup(self, 1000 + tries * 7 + k * 1000)
				c.ctype = "collector"
				c.wants_fish = true
				c.favourite = "guppy"
				customers_root.add_child(c)
				c._target_obj = disp
				c._decide()
				if c.state != "ask":
					c.queue_free()
			print("ASK tries for request ", k + 1, ": ", tries)
			await get_tree().process_frame
		await get_tree().process_frame
	if args.has("--spare-test"):
		# Test only: auto-sell spares on; a display tank with two 4★ ♂ and one 4★ ♀ guppies.
		Game.auto_sell_spares = true
		var disp: Node = null
		for o in objects():
			if o is Tank and o.room() == "show" and not o.is_breeding() and not o.is_holding():
				disp = o
				break
		for g in disp.fish.duplicate():
			disp.remove_fish(int(g["id"]))
		for sx in ["m", "m", "f"]:
			var nf: Dictionary = Game.new_fish("guppy", 4, "red", sx)
			nf["age"] = 10
			disp.add_fish(nf)
		var cards_before: int = hud._ask_cards.size()
		for k in 60:
			if disp.fish.is_empty():
				break
			var c := Customer.new()
			c.position = disp.global_position + Vector3(0, 0, 1.2)
			c.setup(self, 5000 + k * 13)
			c.ctype = "collector"
			c.wants_fish = true
			c.favourite = "guppy"
			customers_root.add_child(c)
			c._target_obj = disp
			c._decide()
			await get_tree().process_frame
			if c.state == "ask":
				print("SPARE asked about ", c._ask["fish"]["sex"], " (card shown: ", hud._ask_cards.has(c), ")")
				break
			if not c.basket.is_empty():
				print("SPARE auto-sold a ", c.basket[0]["fish"]["sex"], "; left in tank: ", disp.fish.map(func(x): return x["sex"]))
			else:
				c.queue_free()
		print("SPARE done, tank: ", disp.fish.map(func(x): return x["sex"]))
	if args.has("--book-test"):
		# Test only: discover a variety of each species, then open the Breeding book.
		for sp in Data.FishData.VARIETIES:
			for v in Data.FishData.VARIETIES[sp]:
				if Data.FishData.VARIETIES[sp][v]["kind"] != "common":
					Game.discovered.append(sp + ":" + v)
					break
		hud._fish_tab = "Breeding book"
		hud._open("fish")
		await get_tree().process_frame
	if args.has("--star-test"):
		# Test only: a Star Breeding Tank set to 3★+ guppies with a keeper, and a Top Stars Tank.
		Game.money += 5000
		var st = _build_free("tank_star", "back")
		var tt = _build_free("tank_keep", "back")
		tt.set_keep_job("top")
		var k: Dictionary = Game.hire("keeper")
		for spec in [["m", 2], ["m", 4], ["f", 3], ["f", 5], ["f", 1]]:
			Game.store_fish(Game.new_fish("guppy", spec[1], "red", spec[0]))
		var top := Game.new_fish("guppy", 4, "blue", "f")
		top["age"] = 0
		Game.store_fish(top)
		print("TOP moved ", house_top_fry([top]), " into ", tt.display_name() if tt != null else "none")
		if st != null:
			st.star_want = {"species": "guppy", "variety": "", "stars": 3}
			st.tender = int(k.get("id", -1))
			print("STAR filled ", st.star_fill(true), ": ", st.fish.map(func(f): return Data.fish_label(f)))
			tool.select(st)
		await get_tree().process_frame
	if args.has("--fav-test"):
		# Test only: favourite the first grown fish in storage, try to sell it, and open its close-up.
		for f in Game.fish_storage:
			if Data.FishData.is_adult(f):
				f["fav"] = true
				print("FAV sell gives $", Game.sell_to_market(int(f["id"])), ", still stored: ", Game.fish_storage.has(f), ", for sale: ", Data.for_sale(f))
				hud._fish_details(int(f["id"]))
				break
		await get_tree().process_frame
	if args.has("--best-test"):
		hud._fish_tab = "Best fish"
		hud._open("fish")
		await get_tree().process_frame
	if args.has("--takeout-test"):
		# Test only: "Take out" two fish from the first display tank, then select it.
		for o in objects():
			if o is Tank and o.def["kind"] == "tank" and o.fish.size() >= 2:
				var m: String = hud._take_out(o, [int(o.fish[0]["id"]), int(o.fish[1]["id"])])
				print("TAKEOUT: ", m)
				hud.toast(m)
				tool.select(o)
				break
		await get_tree().process_frame
	for arg in args:
		if arg.begins_with("--ch-end="):
			# Test only: end the current challenge (won / lost); with --ch-keep, pick free play.
			await get_tree().create_timer(0.5).timeout
			var won: bool = arg.substr(9) == "won"
			Game.challenge_state = "won" if won else "failed"
			if not won:
				Game.challenge_fail = "broke"
			Game.challenge_over.emit(won)
			await get_tree().process_frame
			await get_tree().create_timer(0.5).timeout
			if args.has("--ch-keep"):
				var kb: Button = hud._modal.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Keep playing"))[0]
				kb.pressed.emit()
				await get_tree().create_timer(0.5).timeout
				print("CHEND kept: challenge='", Game.challenge, "' state='", Game.challenge_state, "' modal ", hud._modal.visible, " speed ", Game.speed)
	if args.has("--userdir"):
		# Test only: where saves live, and what's there.
		print("USERDIR ", OS.get_user_data_dir(), " files ", DirAccess.get_files_at("user://"))
	if args.has("--dropdown-test"):
		# Test only: open a dropdown in Fish > Storage, then a notice + fish change arrive.
		hud._fish_tab = "Storage"
		hud._open("fish")
		await get_tree().process_frame
		var obs: Array = hud._side_box.find_children("*", "OptionButton", true, false)
		var ob: OptionButton = obs[0]
		ob.show_popup()
		await get_tree().process_frame
		Game.notify.emit("Test notice: a fry was born")
		Game.fish_changed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		print("DROPDOWN still open after notice: ", is_instance_valid(ob) and ob.get_popup().visible, " dirty ", hud._side_dirty)
		await get_tree().create_timer(0.5).timeout
		ob.get_popup().hide()
		await get_tree().process_frame
		await get_tree().process_frame
		print("DROPDOWN closed -> rebuilt: ", not is_instance_valid(ob) or ob.is_queued_for_deletion() or not ob.is_inside_tree(), " dirty ", hud._side_dirty)
		var ob2: OptionButton = hud._side_box.find_children("*", "OptionButton", true, false)[0]
		var before := ob2.selected
		ob2.show_popup()
		await get_tree().process_frame
		ob2.get_popup().index_pressed.emit(1)
		ob2.get_popup().hide()
		await get_tree().process_frame
		await get_tree().process_frame
		var ob3: OptionButton = hud._side_box.find_children("*", "OptionButton", true, false)[0]
		print("DROPDOWN pick applied: before ", before, " now ", ob3.selected, " text ", ob3.text, " dirty ", hud._side_dirty)
	if args.has("--unhappy-log"):
		# Test only: what unhappy shoppers said, and the Wanted tallies.
		for line in Game.game_log.filter(func(x): return String(x).contains("left unhappy")).slice(-12):
			print("UNHAPPY ", line)
		print("WANTS ", Game.stats.get("missed_wants", {}), " species ", Game.stats.get("missed_species", {}))
		var g4: Dictionary = Game.new_fish("guppy", 4, FishData.commons("guppy")[0], "m")
		var g2: Dictionary = Game.new_fish("guppy", 2, FishData.commons("guppy")[0], "m")
		print("FITS family 4★=", Tank.fits(g4, {"max_stars": 3}), " family 2★=", Tank.fits(g2, {"max_stars": 3}), " collector 2★ common=", Tank.fits(g2, {"fancy": true}), " collector 4★=", Tank.fits(g4, {"fancy": true}))
	if args.has("--copy-log"):
		# Test only: press Copy in the Game log and print what it copied.
		hud._copy_log()
		print("COPIED:
", DisplayServer.clipboard_get().substr(0, 900))
	if args.has("--fill-holding") and not holding_tanks().is_empty():
		# Test only: move every stored fish into the first holding tank, then select it.
		var ht: Node = holding_tanks()[0]
		for f in Game.fish_storage.duplicate():
			if ht.fish.size() < ht.capacity():
				ht.add_fish(Game.take_stored_fish(int(f["id"])))
		tool.select(ht)
		await get_tree().process_frame
	if args.has("--order-test") and not order_tanks().is_empty():
		# Test only: deliver two fish, then let every display tank auto-stock "any fish".
		_on_fish_delivered([Game.new_fish("goldfish", 2, "comet", "m"), Game.new_fish("goldfish", 2, "fantail", "f")])
		var ot: Node = order_tanks()[0]
		for o in objects():
			if o is Tank and o.def["kind"] == "tank":
				o.auto_stock = {"species": "*", "varieties": [], "stars": 0}
				auto_stock(o)
		print("ORDER TEST: order tank %d fish, day %.1f s" % [ot.fish.size(), Game.DAY_SECONDS])
		tool.select(ot)
		await get_tree().process_frame
	if args.has("--help-test"):
		# Test only: the first shopper "didn't see" the guppies; a Shop Assistant should help.
		for c in customers_root.get_children():
			c.wants_fish = true
			c.favourite = "guppy"
			c._saw_favourite = false
			c._asked = false
			var n: int = c._plan.size()
			print("HELP TEST: helped=", c._ask_for_help(), " plan ", n, "->", c._plan.size(), " by ", c._helped_by)
			break
	if args.has("--timeout-test"):
		# Test only: build a Timeout Tank, park one storage fish in it, select the breeding tank
		# (or with --timeout-select, the Timeout Tank).
		var tt = _build_free("tank_keep", "back")
		if tt != null:
			if not Game.fish_storage.is_empty():
				tt.add_fish(Game.take_stored_fish(int(Game.fish_storage[0]["id"])))
			print("TIMEOUT TEST: #", tt.number, " at ", tt.position, " fish ", tt.fish.size(), " open holding ", open_holding_tanks().size())
			for o in objects():
				if (args.has("--timeout-select") and o == tt) or (not args.has("--timeout-select") and o is Tank and o.def["kind"] == "breeding"):
					tool.select(o)
					break
			await get_tree().process_frame
	if args.has("--rack-test"):
		# Test only: build a Tank Display Rack, stock it with every kind of tank and bowl.
		Game.money += 1000
		var rk = _build_free("tank_rack", "show")
		if rk != null:
			for id in ["kit_bowl", "kit_small", "kit_large"]:
				Game.stockroom[id] = 5
			rk.fill_now()
			print("RACK TEST: ", rk.position, rk.slots)
			tool.select(rk)
			await get_tree().process_frame
	if args.has("--pair-test"):
		# Test only: build a Pair Breeding Tank, put the stored goldfish pair in, hatch a brood.
		var pt := _build_free("tank_star", "back") as Tank
		if pt != null:
			for f in Game.fish_storage.duplicate():
				if f["species"] == "goldfish" and pt.accepts(f):
					pt.add_fish(Game.take_stored_fish(int(f["id"])))
			pt.breed_days = pt.breed_every() - 1
			pt._on_day()
			print("PAIR TEST: in pair tank %d, holding %d, storage %d" % [pt.fish.size(), holding_tanks()[0].fish.size(), Game.fish_storage.size()])
			tool.select(pt)
			await get_tree().process_frame
	if args.has("--old-tanks-test"):
		# Test only: an old save's Order, Timeout, New Variety, Top Stars and Pair tanks load as
		# Keep Tanks (with the matching setting) and a Star Breeding Tank, fish and all.
		var olds := ["tank_order", "tank_timeout", "tank_finds", "tank_top", "tank_pair"]
		var objs: Array = []
		for i in olds.size():
			objs.append({"id": olds[i], "x": -10.0 + 2.0 * i, "z": 9.5, "rot": 0, "fish": [Game.new_fish("guppy", 3, "normal")]})
		_restore({"objects": objs})
		for o in objects().slice(-olds.size()):
			print("OLDTANK %s -> %s, setting '%s', fish %d, locked %s" % [olds.pop_front(), o.display_name(), o.keep_job, o.fish.size(), o.is_locked()])
		var keep = objects().filter(func(o): return o is Tank and o.is_order()).back()
		tool.select(keep)
		await get_tree().process_frame
	if args.has("--show-popup"):
		# Test only: the new-show pop-up (skipped while the bot plays).
		Game.autoplay = false
		hud._modal.visible = false
		hud._next_show_popup()
		await get_tree().process_frame
		await get_tree().process_frame
	if args.has("--last-report") and not Game.history.is_empty():
		# Test only: show the latest monthly report for the screenshot.
		hud._modal.visible = false
		hud._show_report(Game.history.back())
		await get_tree().process_frame
		await get_tree().process_frame
	print("STATE day=", Game.abs_day, " money=", Game.money, " objects=", objects().size(), " storage=", Game.fish_storage.size(),
		" tankfish=", objects().filter(func(o): return o is Tank).reduce(func(a, o): return a + o.fish.size(), 0),
		" staff=", Game.staff.size(), " loans=", Game.loans.size(), " book=", Game.discovered.size(), " rep=", Game.reputation)
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	img.save_png(path)
	print("saved ", path)
	get_tree().quit()


## Test only (--clip-test): prints CLIP lines for every item whose model sticks out of its
## footprint, or that pokes into a wall when pushed against it in any room and turn.
func _clip_test() -> void:
	var walls: Array[AABB] = []
	for mi in building.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		if b.size.y >= 2.0 and minf(b.size.x, b.size.z) < 0.6:
			walls.append(b)
	print("CLIP walls=", walls.size())
	for id in Data.ITEMS:
		var o := make_object(id)
		objects_root.add_child(o)
		# 1. The model against its own footprint (unturned, at the origin).
		var lb := _model_aabb(o, true)
		var s: Vector2 = Data.ITEMS[id]["size"]
		var over := maxf(maxf(-s.x * 0.5 - lb.position.x, lb.end.x - s.x * 0.5), maxf(-s.y * 0.5 - lb.position.z, lb.end.z - s.y * 0.5))
		if over > 0.02:
			print("CLIP footprint %s sticks out %.2f m (model x %.2f..%.2f z %.2f..%.2f, size %s)" % [id, over, lb.position.x, lb.end.x, lb.position.z, lb.end.z, s])
		# 2. Pushed against each wall of each room it may go in, every turn.
		for room in Data.ITEMS[id]["rooms"]:
			var rr: Rect2 = L.room_rect(room)
			if rr.size == Vector2.ZERO:
				continue
			for r in 4:
				o.set_rot(r)
				var sz: Vector2 = o.size2()
				var c := rr.get_center()
				var spots := [Vector2(rr.position.x + sz.x * 0.5, c.y), Vector2(rr.end.x - sz.x * 0.5, c.y),
					Vector2(c.x, rr.position.y + sz.y * 0.5), Vector2(c.x, rr.end.y - sz.y * 0.5),
					rr.position + sz * 0.5, rr.end - sz * 0.5]
				for sp in spots:
					o.position = Vector3(sp.x, 0, sp.y)
					var wb := _model_aabb(o, false).grow(-0.01)
					for w in walls:
						if wb.intersects(w):
							var i := wb.intersection(w)
							print("CLIP wall %s in %s rot %d at (%.2f, %.2f): %.2f x %.2f m into wall at (%.1f, %.1f)" % [id, room, r, sp.x, sp.y, i.size.x, i.size.z, w.get_center().x, w.get_center().z])
							break
		o.free()
	# 3. Front check: a small tank against the showroom's west wall.
	var rr := L.room_rect("show")
	for r in 4:
		var sz: Vector2 = Vector2(0.5, 1.0) if r % 2 == 1 else Vector2(1.0, 0.5)
		var rect := Rect2(Vector2(rr.position.x, 0.0), sz)
		print("CLIP front tank_small rot %d against west wall: %s" % [r, can_place("tank_small", rect, null, r)])
	print("CLIP done")


## Test only (--input-test): opens a side panel, clicks empty ground (should close it), then
## turns/tilts the camera with a middle-button drag and an Alt + left drag. Prints INPUT lines.
func _input_test() -> void:
	await get_tree().create_timer(1.0).timeout
	hud._open("goals")
	await get_tree().process_frame
	var floor_pt: Vector2 = rig.camera.unproject_position(Vector3(2, 0, 4))
	_click(MOUSE_BUTTON_LEFT, floor_pt, true, false)
	_click(MOUSE_BUTTON_LEFT, floor_pt, false, false)
	await get_tree().process_frame
	print("INPUT side panel open after empty click: ", hud._side.visible)
	for alt in [false, true]:
		var y0: float = rig._yaw_goal
		var t0: float = rig._tilt_goal
		var btn := MOUSE_BUTTON_LEFT if alt else MOUSE_BUTTON_MIDDLE
		_click(btn, floor_pt, true, alt)
		for i in 20:
			var mm := InputEventMouseMotion.new()
			mm.position = floor_pt + Vector2(i * 6, i * 3)
			mm.relative = Vector2(6, 3)
			mm.alt_pressed = alt
			Input.parse_input_event(mm)
			await get_tree().process_frame
		_click(btn, floor_pt, false, alt)
		await get_tree().process_frame
		print("INPUT %s drag: yaw %+.1f, tilt %+.1f, selected %s" % ["alt+left" if alt else "middle",
			rig._yaw_goal - y0, rig._tilt_goal - t0, tool.selected])


func _click(btn: MouseButton, at: Vector2, down: bool, alt: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = btn
	mb.pressed = down
	mb.position = at
	mb.alt_pressed = alt
	Input.parse_input_event(mb)


## Test only (--people-test): drops small tanks on people standing in the shop, then
## reports anyone still inside furniture.
func _people_test() -> void:
	await get_tree().create_timer(12.0).timeout
	Game.money += 20000
	var n := 0
	for p in customers_root.get_children() + staff_root.get_children():
		var at := Vector3(snappedf(p.global_position.x, 0.25), 0, snappedf(p.global_position.z, 0.25))
		var id := "tank_small" if L.room_at(Vector2(at.x, at.z)) != "" else ""
		if id != "" and can_place(id, Rect2(Vector2(at.x - 0.5, at.z - 0.25), Vector2(1.0, 0.5)), null)["ok"]:
			place(id, at, 0)
			n += 1
	print("PEOPLE placed %d tanks on people" % n)
	await get_tree().create_timer(0.5).timeout
	var inside := 0
	for p in customers_root.get_children() + staff_root.get_children():
		for o in objects():
			if not o.def.get("walkable", false) and o.rect().has_point(Vector2(p.global_position.x, p.global_position.z)):
				inside += 1
				print("PEOPLE still inside ", o.item_id, " at ", p.global_position)
	print("PEOPLE inside=", inside)


func _model_aabb(o: Node3D, local: bool) -> AABB:
	var out := AABB()
	var first := true
	var inv := o.global_transform.affine_inverse()
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.visible or m.mesh == null:
			continue
		var t := m.global_transform
		if local:
			t = inv * t
		var b := t * m.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


## Screenshot helper: open the Build panel and hold `id` over the middle of the screen.
func _side_demo_place(id: String) -> void:
	await get_tree().create_timer(1.0).timeout
	hud._build_cat = Data.ITEMS[id]["cat"]
	hud._open("build")
	tool.start_place(id)
	var mid := get_viewport().get_visible_rect().size * Vector2(0.5, 0.55)
	Input.warp_mouse(mid)
	await get_tree().process_frame
	tool._update_ghost(mid)


## Test mode only (--fast): play the routine moves a player would, so a long run shows
## whether the economy works: keep the stockroom ordered and move stored fish into the
## showroom tanks (keeping two of each species back for breeding).
func _test_player() -> void:
	if Game.show_entry.is_empty():
		var best: Dictionary = {}
		for f in Game.fish_storage:
			if Game.can_enter(f) and (best.is_empty() or Game.show_score(f) > Game.show_score(best)):
				best = f
		if not best.is_empty():
			Game.enter_show(Game.take_stored_fish(int(best["id"])))
	for id in Data.PRODUCTS:
		if not Data.PRODUCTS[id].get("kit", false) and int(Game.stockroom.get(id, 0)) + Game.units_ordered(id) < 12 and Game.money > 1500:
			Game.order_supplies(id)
	for o in objects():
		if o is Tank and o.room() == "show" and not o.is_breeding():
			var species: String = o.fish[0]["species"] if not o.fish.is_empty() else ""
			for f in Game.fish_storage.duplicate():
				if o.fish.size() >= o.capacity():
					break
				if species == "" or f["species"] == species:
					o.add_fish(Game.take_stored_fish(int(f["id"])))


## Test mode only (--smart): play like a sensible new player. Hire a keeper, breed the
## goldfish pair too, keep showroom tanks full of adults, add tanks and decor as money
## allows. Prints a DAY line every 5 days so a run shows where the money goes.
func _smart_player() -> void:
	var d := Game.abs_day
	if d == 2:
		Game.hire("keeper")
		var b := _build_free("tank_breeding", "back")
		if b != null:
			for f in Game.fish_storage.duplicate():
				if f["species"] == "goldfish":
					b.add_fish(Game.take_stored_fish(int(f["id"])))
	# Keep breeding tanks going: retire old breeders, top up with young adults of the
	# same species (1 male, 2 females), as a player would.
	for b in objects().filter(func(o): return o is Tank and o.is_breeding()):
		if not b.fish.is_empty():
			b.set_meta("sp", b.fish[0]["species"])
		var sp: String = b.get_meta("sp", "guppy")
		for f in b.fish.duplicate():
			if Data.FishData.days_left(f) <= 12:
				Game.store_fish(b.remove_fish(int(f["id"])))
		for sex in ["m", "f"]:
			var want := 1 if sex == "m" else 2
			var have: int = b.fish.filter(func(f): return f.get("sex", "m") == sex).size()
			while have < want:
				var pick: Dictionary = {}
				for f in Game.fish_storage:
					if f["species"] == sp and f.get("sex", "m") == sex and Data.FishData.is_adult(f) and Data.FishData.days_left(f) > 30:
						if pick.is_empty() or int(f["stars"]) > int(pick["stars"]):
							pick = f
				# None in storage? Take a young one back out of a showroom tank.
				var from_tank: Node = null
				if pick.is_empty():
					for o in objects().filter(func(x): return x is Tank and x.room() == "show"):
						for f in o.fish:
							if f["species"] == sp and f.get("sex", "m") == sex and Data.FishData.is_adult(f) and Data.FishData.days_left(f) > 30 and Data.for_sale(f):
								if pick.is_empty() or int(f["stars"]) > int(pick["stars"]):
									pick = f
									from_tank = o
				if pick.is_empty():
					break
				b.add_fish(Game.take_stored_fish(int(pick["id"])) if from_tank == null else from_tank.remove_fish(int(pick["id"])))
				have += 1
	# Supplies: same as the plain test player.
	for id in Data.PRODUCTS:
		if not Data.PRODUCTS[id].get("kit", false) and int(Game.stockroom.get(id, 0)) + Game.units_ordered(id) < 12 and Game.money > 800:
			Game.order_supplies(id)
	# Shows: always enter the best fish that fits, from storage or a display tank.
	if Game.show_entry.is_empty():
		var best: Dictionary = {}
		var from: Node = null
		for f in Game.fish_storage:
			if Game.can_enter(f) and (best.is_empty() or Game.show_score(f) > Game.show_score(best)):
				best = f
				from = null
		for o in objects().filter(func(x): return x is Tank and x.room() == "show"):
			for f in o.fish:
				if Game.can_enter(f) and (best.is_empty() or Game.show_score(f) > Game.show_score(best)):
					best = f
					from = o
		if not best.is_empty():
			Game.enter_show(Game.take_stored_fish(int(best["id"])) if from == null else from.remove_fish(int(best["id"])))
	# Hall of Fame once it's affordable, with a trophy cabinet and a bowl shelf.
	if not Game.owned_plots.has("hall") and Game.money > 15000:
		Game.buy_plot("hall")
		_build_free("trophy_case", "hall")
		_build_free("bowl_shelf", "hall")
	# Retire winners before old age takes them.
	if free_bowls() > 0:
		var pool: Array = Game.fish_storage.duplicate()
		for o in objects().filter(func(x): return x is Tank and not x.in_hall()):
			pool.append_array(o.fish)
		for f in pool:
			if Game.can_retire(f) and Data.FishData.days_left(f) <= 12 and free_bowls() > 0:
				retire_fish(int(f["id"]))
	# Adults from storage into the showroom.
	var shows := objects().filter(func(o): return o is Tank and o.room() == "show")
	for o in shows:
		for f in Game.fish_storage.duplicate():
			if o.fish.size() >= o.capacity():
				break
			if Data.FishData.is_adult(f):
				o.add_fish(Game.take_stored_fish(int(f["id"])))
	var adults_waiting := Game.fish_storage.filter(func(f): return Data.FishData.is_adult(f)).size()
	if adults_waiting > 12 and shows.size() >= 6:
		Game.sell_many_to_market(Game.market_surplus(3))
	if adults_waiting >= 4 and Game.money > 2000 and shows.size() < 6:
		var t := _build_free("tank_medium", "show")
		if t != null:
			_build_free("plant", "show", t.position)
	var brd: Array = []
	for b in objects().filter(func(o): return o is Tank and o.is_breeding()):
		var bits: Array = []
		for f in b.fish:
			bits.append("%s%s%d" % [String(f["species"]).left(2), f.get("sex", "?"), Data.FishData.days_left(f)])
		brd.append("/".join(bits) + ("|ok" if b.breeding_plan()["ok"] else "|NO") + "|d%d" % int(b.dirt))
	print("BREED ", d, " ", brd)
	print("DAY ", d, " cust_in_shop=", customers_root.get_child_count(), " hall=", hall_prestige(), " awards=", Game.awards.size(), " wins=", Game.totals["shows_won"], " grand=", Game.totals["grand_won"], " unlocked=", Game.unlocked.size(), " retired=", objects().filter(func(o): return o is BowlShelf).reduce(func(a, o): return a + o.retired.size(), 0), " died=", Game.stats.get("fish_died", 0), " money=", Game.money, " storage=", Game.fish_storage.size(), " waiting_adults=", adults_waiting,
		" show_tanks=", shows.size(), " show_fish=", shows.reduce(func(a, o): return a + o.fish.size(), 0),
		" appeal=", int(showroom_appeal()), " rate=", snappedf(customer_rate(), 0.01), " rep=", int(Game.reputation),
		" dirt=", objects().filter(func(o): return o is Tank).map(func(o): return int(o.dirt)),
		" shelf=", objects().filter(func(o): return o is Shelf).map(func(o): return o.total_units()),
		" stockroom=", Game.stockroom.values().reduce(func(a, v): return a + int(v), 0)) if d % 5 == 0 else null


## Test helper: build `id` at the first free spot in `room` (near `near` if given).
func _build_free(id: String, room: String, near = null) -> Node3D:
	var cost := int(Data.ITEMS[id]["cost"])
	if Game.money < cost:
		return null
	var p = free_spot(id, room, near)
	if p == null:
		return null
	Game.spend(cost, "construction")
	return place(id, p, 0)


## A clear spot in a room for an item (the nearest to `near` if given), or null.
func free_spot(id: String, room: String, near = null):
	var r := L.room_rect(room)
	var spots: Array = []
	var x := r.position.x + 1.0
	while x < r.end.x - 0.5:
		var z := r.position.y + 1.0
		while z < r.end.y - 0.5:
			spots.append(Vector3(x, 0, z))
			z += 0.5
		x += 0.5
	if near != null:
		spots.sort_custom(func(a, b): return a.distance_to(near) < b.distance_to(near))
	var size: Vector2 = Data.ITEMS[id]["size"]
	for p in spots:
		var rect := Rect2(Vector2(p.x, p.z) - size * 0.5, size).grow(0.6)
		if can_place(id, Rect2(Vector2(p.x, p.z) - size * 0.5, size), null)["ok"] and can_place("rug", rect, null)["ok"] and _clear_of_all(rect):
			return p
	return null


func _clear_of_all(r: Rect2) -> bool:
	for o in objects():
		if o.rect().intersects(r):
			return false
	return true


# --- Expansion --------------------------------------------------------------------------

func _on_plots_changed() -> void:
	var old_hall := L.hall() if L.has_hall else Rect2()
	L.apply_plots(Game.owned_plots)
	# The east wing pushes the Hall of Fame out: everything in it goes along.
	if L.has_hall and old_hall.has_area() and not is_equal_approx(old_hall.position.x, L.hall().position.x):
		var shift := L.hall().position.x - old_hall.position.x
		var movers: Array = objects() + customers_root.get_children() + staff_root.get_children()
		for n in movers:
			if old_hall.has_point(Vector2(n.position.x, n.position.z)):
				n.position.x += shift
		heatmap.move_area(old_hall, shift)
	heatmap.fit()
	building.rebuild()
	_fit_nav_area()
	_fit_build_grid()
	objects_changed()


## Only bake navigation over the building and the pavement out front.
func _fit_nav_area() -> void:
	var b := L.indoors()
	nav.navigation_mesh.filter_baking_aabb = AABB(Vector3(b.position.x - 1.0, -1.0, b.position.y - 5.0),
		Vector3(b.size.x + 2.0, 4.0, b.size.y + 6.0))


## The build grid: a dark line every metre and a lighter one at every half metre, so it
## shows up on light floors (tiles from the room's corner, matching the walls).
static func _build_grid_material(size: Vector2) -> StandardMaterial3D:
	const PX := 128  # one texture tile = 1 m
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var major := Color(0.08, 0.14, 0.22, 0.6)
	var minor := Color(0.08, 0.14, 0.22, 0.32)
	for i in PX:
		for w in [PX / 2 - 1, PX / 2]:
			img.set_pixel(i, w, minor)
			img.set_pixel(w, i, minor)
		for w in [0, 1, PX - 2, PX - 1]:
			img.set_pixel(i, w, major)
			img.set_pixel(w, i, major)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(size.x, size.y, 1.0)
	mat.texture_repeat = true
	return mat


func _fit_build_grid() -> void:
	var b := L.indoors()
	var pm := PlaneMesh.new()
	pm.size = b.size
	_build_grid.mesh = pm
	_build_grid.material_override = _build_grid_material(b.size)
	_build_grid.position = Vector3(b.get_center().x, 0.025, b.get_center().y)



# --- Saving -----------------------------------------------------------------------------

## A month has ended: the heatmap and the visit counts start again, keeping the last month.
func _roll_traffic() -> void:
	heatmap.roll()
	for o in objects():
		o.traffic = [0, 0, o.traffic[0], o.traffic[1]]


## The world part of a save: everything built (with tank fish and shelf stock) and the camera.
func to_save() -> Dictionary:
	var objs: Array = []
	for o in objects():
		var e := {"id": o.item_id, "x": o.position.x, "z": o.position.z, "rot": o.rot}
		if o is Tank:
			e["fish"] = o.fish.duplicate(true)
			e["showcase"] = o.showcase
			e["auto_stock"] = o.auto_stock.duplicate(true)
			e["dirt"] = o.dirt
			e["issue"] = o.issue
			e["theme"] = o.theme
			if o.paint_color != "":
				e["paint"] = o.paint_color
			e["issue_days"] = o.issue_days
			e["callout"] = o.callout
			e["breed_days"] = o.breed_days
			e["num"] = o.number
			if o.is_keep():
				e["keep_job"] = o.keep_job
			if o.is_star():
				e["star_want"] = o.star_want.duplicate()
				e["tender"] = o.tender
		elif o is Shelf:
			e["slots"] = o.to_save()
		elif o is BowlShelf:
			e["retired"] = o.retired.duplicate(true)
		if o.traffic.any(func(n): return n > 0):
			e["traffic"] = o.traffic.duplicate()
		objs.append(e)
	return {"objects": objs, "heatmap": heatmap.to_save(), "camera": [rig.position.x, rig.position.z, rig.distance, rig.yaw]}


func _restore(w: Dictionary) -> void:
	for e in w.get("objects", []):
		if Data.OLD_TANKS.has(e["id"]):
			# The Order, Timeout, New Variety and Top Stars Tanks are Keep Tanks now, and the
			# Pair Breeding Tank a Star Breeding Tank.
			var was: Array = Data.OLD_TANKS[e["id"]]
			e["id"] = was[0]
			if was[0] == "tank_keep":
				e["keep_job"] = was[1]
		if not Data.ITEMS.has(e["id"]):
			continue
		var o := place(e["id"], Vector3(float(e["x"]), 0, float(e["z"])), int(e["rot"]))
		var traffic: Array = e.get("traffic", [])
		if traffic.size() == 4:
			o.traffic = traffic
		if o is Tank:
			for f in e.get("fish", []).filter(func(x): return Data.SPECIES.has(x.get("species", ""))):
				o.add_fish(f)
			o.breed_days = int(e.get("breed_days", 0))
			if int(e.get("num", 0)) > 0:
				o.set_number(int(e["num"]))
			var sw: Dictionary = e.get("star_want", {})
			if Data.SPECIES.has(sw.get("species", "")):
				o.star_want = sw
			o.tender = int(e.get("tender", -1))
			o.set_keep_job(String(e.get("keep_job", "")))
			o.dirt = float(e.get("dirt", 0.0))
			o.issue = String(e.get("issue", ""))
			o.set_theme(String(e.get("theme", "")), true)
			o.set_paint(String(e.get("paint", "")))
			o.issue_days = int(e.get("issue_days", 0))
			o.callout = bool(e.get("callout", false))
			o._update_water()
			o._update_water()
			if e.get("showcase", false):
				o.set_showcase(true)
			var want: Dictionary = e.get("auto_stock", {})
			o.auto_stock = want if (Data.SPECIES.has(want.get("species", "")) or want.get("species", "") == "*") else {}
		elif o is Shelf:
			o.restore(e.get("slots"), str(e.get("product", "")), int(e.get("units", 0)))
		elif o is BowlShelf:
			for f in e.get("retired", []).filter(func(x): return Data.SPECIES.has(x.get("species", ""))):
				o.add_retired(f)
	heatmap.restore(w.get("heatmap", {}))
	var cam: Array = w.get("camera", [])
	if cam.size() == 4:
		rig.look_at_point(Vector3(float(cam[0]), 0, float(cam[1])), float(cam[2]), float(cam[3]))
	_count_showcases()


## Set one part of a room's style (Build > Decor; free) and rebuild the walls and floors.
## `value` "" puts the room's usual look back.
func set_decor(key: String, value: String) -> void:
	if value == "":
		Game.decor.erase(key)
	else:
		Game.decor[key] = value
	building.rebuild()
	Game.add_log("build", "Restyled: %s = %s" % [key, value if value != "" else "default"])


func save_game(path: String = SaveGame.MANUAL) -> bool:
	var ok := SaveGame.save(path, self)
	if ok:
		Game.notify.emit("Game saved")
	return ok


func load_game(path: String = SaveGame.MANUAL) -> void:
	SaveGame.load_game(path, get_tree())


func new_game() -> void:
	Game.reset()
	get_tree().reload_current_scene()
