extends "res://scripts/world/placeable.gd"
## A fish tank (display tanks in the showroom, breeding tanks in the back room).
## Holds up to `capacity` fish. Display tanks sell to customers: the better the tank's
## appeal (its size, decor nearby, star quality of its fish, showcasing), the likelier a
## sale and the higher the price. A breeding tank with two fish of the same species makes
## a batch of fry every few days; they go to the back-room fish storage.

const FishSwim := preload("res://scripts/world/fish_swim.gd")
const BuildUtil := preload("res://scripts/lib/build_util.gd")
const FishData := preload("res://scripts/fish_data.gd")
const Genetics := preload("res://scripts/genetics.gd")
const FishArt := preload("res://scripts/fish_art.gd")

## The office tank model's water space, in its own (unscaled) coordinates.
const INSIDE_MIN := Vector3(-0.575, 0.69, -0.282)
const INSIDE_MAX := Vector3(0.575, 1.24, 0.282)

var fish: Array = []
var showcase := false
## Display tanks only: {species, varieties, stars} to keep the tank topped up with
## (species "*" any kind, varieties [] any variety, stars 0 any). Empty = off, which is how
## every tank starts. See main.gd auto_stock().
var auto_stock := {}
## Flat pictures of the kinds of fish inside, on the lid; a sign over showroom tanks with
## nothing for sale; a sign over breeding tanks with what's coming.
var _top: Node3D
var _tag: Label3D
var _tags_dirty := false
var breed_days := 0
## 0 clean .. 100 filthy. Rises daily, a fish keeper brings it back to 0.
var dirt := 0.0
## What's wrong with it (a key of Data.ISSUES), or "".
var issue := ""
var issue_days := 0
## Someone's been called out to fix it tomorrow morning.
var callout := false
## The vet or handyman on their way to fix it.
var fixer: Node = null
var _issue_tag: Label3D
## Decoration inside the tank (a key of Data.TANK_THEMES).
var theme := ""
var _theme_node: Node3D
## The player's own paint colour (HTML, "" = the tank's usual look). Free to change.
var paint_color := ""
var _shell: Node3D
## The staff member on their way to clean it (so two keepers don't both come).
var claimed_by: Node
## Already told the player breeding has stopped for dirty water (until it's cleaned).
var _warned_dirty := false
## Whether this breeding tank had a working pair yesterday (to say when it stops).
var _was_breeding := false
var _water: MeshInstance3D
var _water_mat: StandardMaterial3D
var _inside := AABB()
var _swimmers := {}
var _spot: SpotLight3D
var _sign: Label3D
## Shop-wide tank number (#1, #2...), shown on a badge over the tank and in every tank name.
var number := 0
var _num_tag: Label3D
## Ids of fish a shopper is asking you about right now (no one else can take them meanwhile).
var asked_ids := {}


func is_breeding() -> bool:
	return def["kind"] == "breeding"


## A back-room holding tank: fish from the market arrive here. Nothing breeds in it.
func is_holding() -> bool:
	return def["kind"] == "holding"


func display_name() -> String:
	var n := "%s #%d" % [def["name"], number] if number > 0 else String(def["name"])
	if is_keep() and Data.KEEP_JOBS[keep_job]["tag"] != "":
		n += " (%s)" % Data.KEEP_JOBS[keep_job]["tag"]
	return n


func set_number(n: int) -> void:
	number = n
	_update_number_tag()


func _update_number_tag() -> void:
	if _num_tag == null:
		return
	var sale := has_for_sale() and fish.any(func(f): return sale_pct_of(f) > 0 and FishData.is_adult(f))
	_num_tag.text = ("#%d  SALE" % number) if sale else "#%d" % number
	_num_tag.modulate = Color("#ff6b5a") if sale else Color("#ffe27a")
	_num_tag.visible = number > 0


## A Keep Tank: nothing takes fish out of it but you. What lands in it by itself is its
## `keep_job` (a key of Data.KEEP_JOBS).
var keep_job := ""


func is_keep() -> bool:
	return def.get("keep", false)


## Change what this Keep Tank collects (and its colour with it).
func set_keep_job(job: String) -> void:
	if not is_keep() or not Data.KEEP_JOBS.has(job):
		return
	keep_job = job
	if _shell != null:
		_style_shell()
	if world != null:
		world.objects_changed()


## A Keep Tank set to nothing: fish wait here, growing, until you move them.
func is_timeout() -> bool:
	return is_keep() and keep_job == ""


## A Keep Tank set to new 4- and 5-star fry: they land here when they're bred.
func is_top() -> bool:
	return is_keep() and keep_job == "top"


## A Star Breeding Tank: keeps itself stocked with the best pair of the breed you pick.
func is_star() -> bool:
	return def.get("star", false)


## Star Breeding Tank: what to breed {"species", "variety" ("" = any), "stars" (lowest)},
## and the Fish Keeper (staff id) assigned to tend it, or -1.
var star_want := {}
var tender := -1


## The Fish Keeper tending this tank (their staff entry), or {} if nobody is.
func tender_info() -> Dictionary:
	if tender < 0:
		return {}
	for s in Game.staff:
		if int(s["id"]) == tender and s["role"] == "keeper":
			return s
	return {}


func star_matches(f: Dictionary) -> bool:
	if star_want.is_empty() or not FishData.is_adult(f):
		return false
	var v: String = star_want.get("variety", "")
	return f["species"] == star_want.get("species", "") and (v == "" or f["variety"] == v) \
		and int(f["stars"]) >= int(star_want.get("stars", 0))


## Star Breeding Tank: fish that don't match make way, an empty place is filled with the
## best match you own (from storage, holding tanks and the Top Stars and New Variety Tanks;
## with `force`, every Keep Tank),
## and with `upgrade` a better fish replaces the one in here. A fish you put in yourself
## (`star_pin`) stays unless `force` (the "Put in the best pair I own" button).
## Returns how many fish moved in.
func star_fill(upgrade: bool = false, force: bool = false) -> int:
	if not is_star() or world == null or not Data.SPECIES.has(star_want.get("species", "")):
		return 0
	if force:
		for f in fish:
			f.erase("star_pin")
	for f in fish.duplicate():
		if not star_matches(f) and not f.get("star_pin", false):
			_star_out(f)
	var cands: Array = []
	for f in Game.fish_storage:
		if star_matches(f):
			cands.append([f, null])
	# Clicking the button (force) takes from every Keep Tank; restocking by itself leaves fish
	# you parked or just ordered alone.
	for h in world.holding_tanks().filter(func(o): return force or not o.is_locked() or o.is_top() or o.is_finds()):
		for f in h.fish:
			if star_matches(f):
				cands.append([f, h])
	var moved := 0
	var who: Dictionary = tender_info()
	for sex in ["m", "f"]:
		var best: Array = []
		var best_q := -1.0
		for c in cands:
			if c[0].get("sex", "m") == sex and Genetics.quality(c[0]) > best_q:
				best = c
				best_q = Genetics.quality(c[0])
		if best.is_empty():
			continue
		var cur: Array = fish.filter(func(g): return g.get("sex", "m") == sex)
		if cur.is_empty():
			if _star_in(best):
				moved += 1
		elif upgrade and not cur[0].get("star_pin", false) and best_q > Genetics.quality(cur[0]) + 0.01:
			_star_out(cur[0])
			if _star_in(best):
				moved += 1
				Game.notify.emit("%s put a better %s in %s: %s" % [who.get("name", "You"), "♂" if sex == "m" else "♀", display_name(), Data.fish_label(best[0])])
	if moved > 0:
		Game.add_log("fish", "%s stocked itself with %d fish" % [display_name(), moved])
		world.objects_changed()
		Game.fish_changed.emit()
	return moved


func _star_in(c: Array) -> bool:
	var id := int(c[0]["id"])
	var got: Dictionary = Game.take_stored_fish(id) if c[1] == null else c[1].remove_fish(id)
	if got.is_empty():
		return false
	if add_fish(got):
		return true
	Game.store_fish(got)
	return false


func _star_out(f: Dictionary) -> void:
	var got: Dictionary = remove_fish(int(f["id"]))
	if got.is_empty():
		return
	for h in world.open_holding_tanks():
		if h.fish.size() < h.capacity() and h.add_fish(got):
			return
	Game.store_fish(got)


## A Show Tank: your best show fish, one of each species. Never sold; customers come to look.
func is_showfish() -> bool:
	return def.get("showfish", false)


## What this Show Tank's fish do for the shop: their show scores above 40, plus 4 a ribbon.
## Nothing from the back room, where customers can't see it.
func show_prestige() -> int:
	if not is_showfish() or room() == "back":
		return 0
	var p := 0.0
	for f in fish:
		p += maxf(Game.show_score(f) - 40.0, 0.0) / 4.0 + 4.0 * int(f.get("ribbon", 0))
	return int(round(p))


## A New Variety Tank: new-to-you varieties land here when they're bred.
func is_finds() -> bool:
	return is_keep() and keep_job == "finds"


## A Keep Tank or Show Tank: nothing but you takes fish out of it.
func is_locked() -> bool:
	return is_keep() or is_showfish()


## A Keep Tank set to market deliveries: they arrive here and stay until you move them.
func is_order() -> bool:
	return is_keep() and keep_job == "order"


## A Star Breeding Tank: one male and one female, kept safe from stocking.
func is_pair() -> bool:
	return def.get("pair", false)


## Whether this fish can go in (a pair tank takes one of each sex, of one species).
func accepts(f: Dictionary) -> bool:
	if fish.size() >= capacity():
		return false
	if def.has("max_stars") and int(f["stars"]) > int(def["max_stars"]):
		return false  # a Bulk Sale Tank only takes 1- to 3-star fish
	if not is_pair():
		return true
	for g in fish:
		if g.get("sex", "") == f.get("sex", "") or g["species"] != f["species"]:
			return false
	return true


## Days between broods (a Golden Breeding Tank is quicker).
func breed_every() -> int:
	return int(def.get("breed_days", Data.BREED_DAYS))


func capacity() -> int:
	return int(def["capacity"])


func _build_model() -> void:
	var size: Vector2 = def["size"]
	var h := float(def["height"])
	var tank := Synty.office_tank()
	model.add_child(tank)
	var b := Synty.bounds(tank)
	var s := Vector3(size.x / b.size.x, h / b.size.y, size.y / b.size.z)
	tank.scale = s
	tank.position = Vector3(-(b.position.x + b.size.x * 0.5) * s.x, -b.position.y * s.y, -(b.position.z + b.size.z * 0.5) * s.z)
	_shell = tank
	_style_shell()
	var lo := tank.position + INSIDE_MIN * s
	var hi := tank.position + INSIDE_MAX * s
	_inside = AABB(lo, hi - lo)
	# Tinted water filling the tank, clear when clean and murky green when dirty.
	_water = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = _inside.size * Vector3(0.98, 0.92, 0.96)
	_water.mesh = box
	_water.position = _inside.get_center() - Vector3(0, _inside.size.y * 0.04, 0)
	_water_mat = StandardMaterial3D.new()
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.1
	_water_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water.material_override = _water_mat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(_water)
	_update_water()
	if def.get("rainbow", false):
		_rainbow_backdrop()


## The tank's colours: the player's paint, else gold / its kind's paint / tint.
func _style_shell() -> void:
	var tank := _shell
	if paint_color != "":
		Synty.coat(tank, Color(paint_color))
	elif def.get("gold", false):
		Synty.gild(tank)
	elif is_keep():
		Synty.coat(tank, Data.KEEP_JOBS[keep_job]["paint"])
	elif def.has("paint"):
		Synty.coat(tank, def["paint"])
	elif def.has("tint"):
		Synty.stain_tank(tank, def["tint"])
	elif is_breeding():
		Synty.stain_tank(tank, Color(0.6, 0.8, 1.0))
	elif is_holding():
		Synty.stain_tank(tank, Color(0.7, 0.95, 0.75))


## Paint the tank (free). "" puts its usual colours back.
func set_paint(html: String) -> void:
	if html == paint_color:
		return
	paint_color = html
	if _shell == null:
		return
	# A fresh copy of the model, so going back to the usual look starts clean.
	var fresh := Synty.office_tank()
	fresh.transform = _shell.transform
	model.add_child(fresh)
	model.move_child(fresh, _shell.get_index())
	_shell.queue_free()
	_shell = fresh
	_style_shell()


## Tanks you can paint: the ones customers look at (not the colour-coded back-room kinds).
func can_paint() -> bool:
	return not is_breeding() and not is_holding()


## Pick a decoration for inside the tank. Each decoration is paid for once, then free in
## any tank (`free`, e.g. loading a save, just marks it bought).
func set_theme(id: String, free: bool = false) -> bool:
	if id != "" and not Game.owned_themes.has(id):
		if not free and not Game.spend(int(Data.TANK_THEMES[id]["cost"]), "construction"):
			return false
		Game.owned_themes.append(id)
	if id == theme:
		return true
	theme = id
	_build_theme()
	if world != null:
		world.objects_changed()
	return true


## The decoration's models on the tank floor, sized to the tank.
func _build_theme() -> void:
	if _theme_node != null:
		_theme_node.queue_free()
		_theme_node = null
	if theme == "" or _inside.size == Vector3.ZERO:
		return
	_theme_node = Node3D.new()
	model.add_child(_theme_node)
	var floor_y := _inside.position.y
	var c := _inside.get_center()
	# The models are made for an unscaled tank inside (0.55 tall, 0.56 deep).
	var k := minf(_inside.size.y / (INSIDE_MAX.y - INSIDE_MIN.y), _inside.size.z / (INSIDE_MAX.z - INSIDE_MIN.z))
	for p in Data.TANK_THEMES[theme].get("models", []):
		var scene: PackedScene = load("res://assets/tank_decor/%s.glb" % p[0])
		if scene == null:
			continue
		var m: Node3D = scene.instantiate()
		_theme_node.add_child(m)
		m.scale = Vector3.ONE * k * float(p[4]) * 1.25
		m.rotation_degrees.y = float(p[3])
		m.position = Vector3(c.x + _inside.size.x * float(p[1]), floor_y, c.z + _inside.size.z * float(p[2]))
		_brighten(m)


## Brighter copies of the decor's materials (shared by every tank), so the colours show
## through the glass and water instead of looking washed out.
static var _bright_mats := {}
static func _brighten(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if not (src is StandardMaterial3D):
				continue
			if not _bright_mats.has(src):
				var b := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				b.emission_enabled = true
				b.emission = b.albedo_color * 0.35
				b.albedo_color = b.albedo_color.lightened(0.1)
				_bright_mats[src] = b
			mi.set_surface_override_material(i, _bright_mats[src])
	for ch in n.get_children():
		_brighten(ch)


## A rainbow picture on the back glass (the Rainbow Tank).
func _rainbow_backdrop() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	grad.colors = PackedColorArray([Color("#ff4d4d"), Color("#ffa53d"), Color("#ffe14d"), Color("#4dd96b"),
		Color("#4da6ff"), Color("#a65cff")])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(_inside.size.x * 0.97, _inside.size.y * 0.9)
	var back := MeshInstance3D.new()
	back.mesh = quad
	back.material_override = mat
	back.position = Vector3(_inside.get_center().x, _inside.get_center().y, _inside.position.z + 0.02)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(back)


func _after_setup() -> void:
	if ghost:
		return
	Game.day_passed.connect(_on_day)
	_top = Node3D.new()
	_top.name = "LidPictures"
	add_child(_top)
	_tag = BuildUtil.label(self, "", Vector3(0, float(def["height"]) + 0.7, 0), 0.0045)
	BuildUtil.hideable(_tag)
	_tag.visible = false
	# Number badge over the front-left corner.
	var sz: Vector2 = def["size"]
	_num_tag = BuildUtil.label(self, "", Vector3(-sz.x * 0.5 + 0.1, float(def["height"]) + 0.2, sz.y * 0.5), 0.0038)
	BuildUtil.hideable(_num_tag)
	_num_tag.font_size = 52
	_num_tag.modulate = Color("#ffe27a")
	set_number(number)
	refresh_tags.call_deferred()


## Something changed (fish in or out, a new day, the tank moved): redraw the lid pictures and
## the sign, once, at the end of the frame.
func refresh_tags() -> void:
	if _tags_dirty or _top == null:
		return
	_tags_dirty = true
	_redraw_tags.call_deferred()


func _redraw_tags() -> void:
	_tags_dirty = false
	if not is_inside_tree():
		return
	_update_number_tag()
	for c in _top.get_children():
		c.free()
	# Lid pictures: the commonest kinds first, at most four, each with a count.
	var groups := {}
	for f in fish:
		var k: String = f["species"] + "|" + String(f.get("variety", ""))
		if not groups.has(k):
			groups[k] = [f, 0]
		groups[k][1] += 1
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return groups[a][1] > groups[b][1])
	keys = keys.slice(0, 4)
	var w: float = (def["size"] as Vector2).x
	var y := float(def["height"]) + 0.015
	for i in keys.size():
		var f: Dictionary = groups[keys[i]][0]
		var x := -w * 0.5 + w * (float(i) + 0.5) / float(maxi(keys.size(), 2))
		var pic := _lid_picture(f)
		pic.position = Vector3(x - 0.06, y, 0.02)
		_top.add_child(pic)
		if int(groups[keys[i]][1]) > 1:
			var n := BuildUtil.label(_top, "%d" % groups[keys[i]][1], Vector3(x + 0.17, y + 0.01, 0.08), 0.0022, false)
			BuildUtil.hideable(n)
			n.rotation_degrees.x = -90.0
	_update_sign()


## A flat picture of the fish lying on the lid (about 26 cm long).
func _lid_picture(f: Dictionary) -> Node3D:
	var sp: String = f["species"]
	if FishArt.has_art(sp):
		var fr := FishArt.frame(f.get("variety", ""), sp)
		var s := Sprite3D.new()
		s.texture = FishArt.sheet(sp)
		s.region_enabled = true
		s.region_rect = fr["rect"]
		s.modulate = fr["tint"]
		s.pixel_size = 0.26 / maxf(1.0, (fr["rect"] as Rect2).size.x)
		s.rotation_degrees.x = -90.0
		s.shaded = false
		s.double_sided = true
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		return s
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.22, 0.1)
	q.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(FishData.variety(sp, f.get("variety", ""))["color"])
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = m
	return q


## Signs over a tank (breeding info, "nothing for sale", showcase) only show while it's
## selected, so they don't pile up on each other. The number badge and problems always show.
var _picked := false


func set_selected(on: bool) -> void:
	super(on)
	_picked = on
	_update_sign()
	if _sign != null:
		_sign.visible = on and showcase


func _update_sign() -> void:
	if _tag == null:
		return
	_tag.visible = false
	if in_hall() or is_holding() or not _picked:
		return
	if is_breeding():
		_tag.text = breeding_sign()
		_tag.modulate = Color("#bfe9ff")
		_tag.font_size = 40
		_tag.visible = _tag.text != ""
	elif is_showfish():
		if room() == "show" and not fish.is_empty():
			_tag.text = "★ SHOW FISH ★"
			_tag.modulate = Color("#ffd45c")
			_tag.font_size = 44
			_tag.visible = true
	elif room() == "show" and not has_for_sale() and issue == "":
		_tag.text = "EMPTY" if fish.is_empty() else "NOTHING FOR SALE"
		_tag.modulate = Color("#ff8a7a")
		_tag.font_size = 56
		_tag.visible = true


## Over a breeding tank: who's in, when the next brood comes and the best new varieties it
## could bring, e.g. "1♂ 2♀ · brood in 2 days / Orange 30%".
func breeding_sign() -> String:
	var p := breeding_plan()
	if fish.is_empty():
		return ""
	if not p["ok"]:
		return "Not breeding: " + ("needs ♂ and ♀" if p["males"].is_empty() or p["females"].is_empty() else "check the fish")
	var lines: Array = ["%d♂ %d♀ · brood in %d day%s" % [p["males"].size(), p["females"].size(), breed_every() - breed_days,
		"" if breed_every() - breed_days == 1 else "s"]]
	if dirt > Data.BREED_DIRT_LIMIT:
		lines[0] = "Paused: water too dirty"
	var odds := brood_odds()
	var have := {}
	for f in fish:
		have[f["variety"]] = true
	var news: Array = []
	for o in odds:
		if not have.has(o[0]) and float(o[1]) >= 0.005:
			news.append("%s %d%%" % [FishData.variety(p["species"], o[0])["name"], int(round(float(o[1]) * 100.0))])
	if not news.is_empty():
		lines.append(" · ".join(PackedStringArray(news.slice(0, 2))))
	return "\n".join(lines)


## Chance of each variety per fry, over every mother and father pairing in here (high to low).
func brood_odds() -> Array:
	var p := breeding_plan()
	if not p["ok"]:
		return []
	var tot := {}
	var n := 0
	for mo in p["females"]:
		for fa in p["males"]:
			n += 1
			for o in Genetics.odds(p["species"], mo["variety"], fa["variety"], Game.unlocked):
				tot[o[0]] = float(tot.get(o[0], 0.0)) + float(o[1])
	var out: Array = []
	for v in tot:
		out.append([v, float(tot[v]) / n])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


func _update_water() -> void:
	if _water_mat == null:
		return
	var t := clampf(dirt / 100.0, 0.0, 1.0)
	_water_mat.albedo_color = Color(0.45, 0.78, 0.95, 0.10).lerp(Color(0.38, 0.45, 0.16, 0.62), t)
	if issue == "bad_water":
		_water_mat.albedo_color = _water_mat.albedo_color.lerp(Color(0.45, 0.32, 0.15, 0.6), 0.6)
	elif issue == "cracked":
		_water_mat.albedo_color.a *= 0.5
	_update_issue_tag()


## A sign over the tank while something's wrong with it.
func _update_issue_tag() -> void:
	if issue == "" and _issue_tag == null:
		return
	if _issue_tag == null:
		_issue_tag = BuildUtil.label(self, "", Vector3(0, float(def["height"]) + 0.45, 0), 0.006)
		_issue_tag.font_size = 56
	_issue_tag.visible = issue != ""
	if issue != "":
		var d: Dictionary = Data.ISSUES[issue]
		_issue_tag.text = "%s %s%s" % [d["icon"], String(d["name"]).to_upper(), "  (help on the way)" if callout or fixer != null else ""]
		_issue_tag.modulate = d["color"]


## Something went wrong (or was put right). Tells the player.
func set_issue(id: String) -> void:
	issue = id
	issue_days = 0
	callout = false
	if id == "":
		fixer = null
	_update_water()
	_update_sign()
	if id != "":
		var d: Dictionary = Data.ISSUES[id]
		var r: Dictionary = Data.STAFF[d["fixer"]]
		Game.notify.emit("%s %s: %s! %s" % [d["icon"], display_name(), String(d["name"]).to_lower(),
			("Your %s is on it." % r["name"]) if Game.staff_count(d["fixer"]) > 0 else
			("Hire a %s (Staff) or call one out from the tank ($%d)." % [r["name"], d["callout"]])])
	Game.issues_changed.emit()


## A vet or handyman (or a call-out) fixed it.
func fix_issue() -> void:
	if issue == "":
		return
	var d: Dictionary = Data.ISSUES[issue]
	Game.add_stat("issues_fixed")
	Game.notify.emit("✔ %s: %s sorted." % [display_name(), String(d["name"]).to_lower()])
	if issue == "bad_water":
		dirt = minf(dirt, 30.0)
	set_issue("")


## Pay for someone to come and fix it tomorrow morning.
func call_out() -> bool:
	if issue == "" or callout:
		return false
	var d: Dictionary = Data.ISSUES[issue]
	if not Game.spend(int(d["callout"]), "callouts"):
		return false
	callout = true
	_update_issue_tag()
	Game.notify.emit("A %s will come and fix %s tomorrow morning ($%d)." % [String(Data.STAFF[d["fixer"]]["name"]).to_lower(),
		display_name(), d["callout"]])
	return true


## Each day: maybe something goes wrong; problems already here do their damage.
func _issue_day() -> void:
	if callout:
		fix_issue()
		return
	if issue == "":
		if fish.is_empty() or Game.abs_day < Data.ISSUE_GRACE_DAYS:
			return
		for id in Data.ISSUES:
			var ch := float(Data.ISSUES[id]["chance"])
			if id == "sick":
				ch += dirt / 100.0 * 0.012
			if randf() < ch:
				set_issue(id)
				return
		return
	issue_days += 1
	if issue == "bad_water":
		dirt = minf(100.0, dirt + 6.0)
		_update_water()
		if issue_days >= 4 and randf() < 0.25:
			set_issue("sick")
		return
	if not fish.is_empty() and randf() < float(Data.ISSUES[issue]["deaths"]):
		var f: Dictionary = fish[randi() % fish.size()]
		remove_fish(int(f["id"]))
		Game.add_stat("fish_died")
		Game.notify.emit("✝ A %s in %s died (%s)." % [FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), display_name(),
			String(Data.ISSUES[issue]["name"]).to_lower()])


## How much dirt costs in appeal: x1 when clean, down to x0.4 when filthy.
func clean_factor() -> float:
	return 1.0 - clampf(dirt / 100.0, 0.0, 1.0) * 0.6


func needs_cleaning() -> bool:
	if in_hall():
		return false
	return dirt >= Data.CLEAN_AT and not fish.is_empty() or dirt >= 50.0


## Tanks in the Hall of Fame never get dirty and grown fish in them never grow old (or get
## sold). Fry still grow up there.
func in_hall() -> bool:
	return room() == "hall"


## Whether this is a breeding tank with a pair in it that's spawning (or would be).
func is_breeding_pair() -> bool:
	return is_breeding() and breeding_plan()["ok"]


## Which tank a keeper goes to first. A breeding pair stops spawning at
## BREED_DIRT_LIMIT, so its tank jumps the queue well before then; then showroom tanks
## (they earn money); then the dirtiest.
func clean_priority() -> float:
	if is_breeding_pair():
		return dirt + 60.0
	return dirt + (30.0 if room() == "show" else 0.0)


func clean() -> void:
	dirt = 0.0
	_warned_dirty = false
	_update_water()
	Game.add_stat("tanks_cleaned")


func add_fish(f: Dictionary) -> bool:
	if not accepts(f):
		return false
	fish.append(f)
	refresh_tags()
	var swimmer := FishSwim.new()
	add_child(swimmer)
	swimmer.setup(f, _inside)
	_swimmers[int(f["id"])] = swimmer
	breed_days = 0
	return true


func remove_fish(id: int) -> Dictionary:
	for i in fish.size():
		if int(fish[i]["id"]) == id:
			var f: Dictionary = fish[i]
			fish.remove_at(i)
			f.erase("star_pin")
			refresh_tags()
			if _swimmers.has(id):
				(_swimmers[id] as Node).queue_free()
				_swimmers.erase(id)
			breed_days = 0
			return f
	return {}


func on_removed() -> void:
	for f in fish.duplicate():
		Game.store_fish(remove_fish(int(f["id"])))


func refund() -> int:
	return int(def["cost"]) / 2


## What this tank's fish add to the Hall of Fame's prestige (0 outside it).
func hall_prestige() -> int:
	if not in_hall():
		return 0
	var p := 0
	for f in fish:
		if FishData.is_adult(f):
			p += int(f["stars"]) + 4 * int(f.get("ribbon", 0))
	return p


# --- Appeal and sales -----------------------------------------------------------------

## How attractive this tank is to customers (0 = bare, ~100 = superb).
func appeal() -> float:
	if is_breeding() or is_holding():
		return 0.0
	var a := float(def["appeal"]) + float(Data.TANK_THEMES.get(theme, {}).get("appeal", 0.0))
	if world != null:
		a += world.decor_appeal_near(global_position)
	if not fish.is_empty():
		var stars := 0.0
		for f in fish:
			stars += float(f["stars"])
		a += stars / fish.size() * 6.0
		a += minf(fish.size(), 8) * 1.5  # a busy tank looks better than a lonely fish
	if showcase:
		a *= Data.SHOWCASE_MULT
	if issue != "":
		a *= 0.2 if issue == "cracked" else 0.5
	return a * clean_factor()


## Price bonus from appeal: up to +50%.
func price_bonus() -> float:
	return minf(appeal(), 100.0) / 200.0


func price_of(f: Dictionary) -> int:
	var p := Data.fish_price(f) * (1.0 + price_bonus()) * float(Game.rule("fish_price_mult", 1.0))
	if def.get("bargain", false):
		p *= 0.9
	p *= 1.0 - Game.fish_sale_pct(f) / 100.0
	p *= 1.0 - float(def.get("discount", 0)) / 100.0  # Bulk Sale Tank: on top of any sale
	return int(round(p))


## How much off this fish is here: any sale you're running, plus this tank's own discount.
func sale_pct_of(f: Dictionary) -> int:
	var left := (1.0 - Game.fish_sale_pct(f) / 100.0) * (1.0 - float(def.get("discount", 0)) / 100.0)
	return int(round((1.0 - left) * 100.0))


## A customer decides whether to buy here. Returns the fish (taken out of the tank) and
## its price, or {} if they don't. Fry aren't for sale.
## Whether a customer could buy anything here (a display tank with a grown fish for sale).
func has_for_sale() -> bool:
	if is_breeding() or is_holding() or in_hall() or is_showfish() or issue == "sick":
		return false
	return fish.any(func(f): return FishData.is_adult(f) and Data.for_sale(f))


## Whether there's a grown fish of this species for sale here.
func has_species_for_sale(species: String) -> bool:
	if is_breeding() or is_holding() or in_hall() or is_showfish():
		return false
	return fish.any(func(f): return f["species"] == species and FishData.is_adult(f) and Data.for_sale(f))


## Whether a shopper with these prefs (see Customer._prefs) would buy this fish.
static func fits(f: Dictionary, prefs: Dictionary) -> bool:
	if prefs.has("max_stars") and int(f["stars"]) > int(prefs["max_stars"]):
		return false
	if prefs.get("fancy", false) and not (int(f["stars"]) >= 4 or FishData.variety(f["species"], f["variety"])["kind"] != "common"):
		return false
	return true


## Whether there's a grown fish of `species` for sale here that this shopper would buy.
func has_match(species: String, prefs: Dictionary) -> bool:
	if not has_species_for_sale(species):
		return false
	return fish.any(func(f): return f["species"] == species and FishData.is_adult(f) and Data.for_sale(f) and fits(f, prefs))


## A customer looks for a fish to buy. Their favourite species (if here) is likelier to sell.
func try_sell(rng: RandomNumberGenerator, favourite: String = "", prefs: Dictionary = {}) -> Dictionary:
	if is_breeding() or is_holding() or in_hall() or is_showfish() or issue == "sick":
		return {}
	var adults := fish.filter(func(f): return FishData.is_adult(f) and Data.for_sale(f) and not asked_ids.has(int(f["id"])))
	# Challenge rules: customers who'll only buy one species.
	var only := Game.only_species()
	if only == "" and Game.rule("picky", false):
		only = favourite
	if only != "":
		adults = adults.filter(func(f): return f["species"] == only)
	# What this kind of customer will buy.
	if prefs.has("max_stars"):
		adults = adults.filter(func(f): return int(f["stars"]) <= int(prefs["max_stars"]))
	if prefs.get("fancy", false):
		adults = adults.filter(func(f): return int(f["stars"]) >= 4 or FishData.variety(f["species"], f["variety"])["kind"] != "common")
	# Your only 4★+ of its kind and sex: shoppers don't ask for it (if you've said so).
	if Game.keep_only_top and world != null:
		adults = adults.filter(func(f): return int(f["stars"]) < Game.ASK_STARS or not world.only_top_of_kind(f))
	if adults.is_empty():
		return {}
	var faves := adults.filter(func(f): return f["species"] == favourite)
	var chance := 0.18 + minf(appeal(), 120.0) / 200.0
	if def.get("bargain", false):
		chance += 0.15  # a bargain is hard to resist
	chance += float(prefs.get("bonus", 0.0))
	if not faves.is_empty():
		chance += 0.25
		adults = faves
	# Fish on sale: likelier to sell, and picked first (25% off: about +15%).
	var best_off := 0
	for f in adults:
		best_off = maxi(best_off, sale_pct_of(f))
	if best_off > 0:
		chance += best_off / 100.0 * 0.6
		adults = adults.filter(func(f): return sale_pct_of(f) == best_off)
	if rng.randf() > chance:
		return {}
	var f: Dictionary = adults[rng.randi() % adults.size()]
	var price := int(round(price_of(f) * float(prefs.get("price", 1.0))))
	if int(f["stars"]) >= Game.ASK_STARS:
		# A 4★ or 5★ fish only goes with your OK: the shopper asks and waits.
		asked_ids[int(f["id"])] = true
		return {"kind": "ask", "fish": f, "name": Data.fish_label(f), "price": price}
	remove_fish(int(f["id"]))
	return {"kind": "fish", "fish": f, "name": Data.fish_label(f), "price": price}


func set_showcase(on: bool) -> void:
	showcase = on
	if on and _spot == null:
		_spot = SpotLight3D.new()
		_spot.position = Vector3(0, 3.2, 0.6)
		_spot.rotation_degrees.x = -75.0
		_spot.spot_range = 5.0
		_spot.spot_angle = 28.0
		_spot.light_energy = 2.2
		_spot.light_color = Color("#fff1c9")
		_spot.shadow_enabled = false
		add_child(_spot)
		_sign = BuildUtil.label(self, "★ Showcase ★", Vector3(0, float(def["height"]) + 0.35, 0), 0.003)
		BuildUtil.hideable(_sign)
		_sign.modulate = Color("#ffd45c")
	if _spot != null:
		_spot.visible = on
		_sign.visible = on and _picked


# --- Breeding ---------------------------------------------------------------------------

## What this tank's fish will do (see genetics.gd).
func breeding_plan() -> Dictionary:
	return Genetics.plan(fish)


func _on_day() -> void:
	if in_hall():
		if dirt > 0.0:
			dirt = 0.0
			_update_water()
		# Time stands still in the Hall of Fame for grown fish, but fry still grow up.
		for f in fish:
			if not FishData.is_adult(f):
				f["age"] = int(f.get("age", 0)) + 1
				if _swimmers.has(int(f["id"])):
					_swimmers[int(f["id"])].refresh_size()
		refresh_tags()
		return
	_issue_day()
	var grime := Data.DIRT_PER_DAY + Data.DIRT_PER_FISH * fish.size()
	if Game.has_perk("slow_dirt"):
		grime *= 0.9
	dirt = minf(100.0, dirt + grime)
	if dirt >= 50.0 and not fish.is_empty():
		Game.note_dirty_tank()
	_update_water()
	refresh_tags()
	# Every fish gets a day older: fry grow, old fish die.
	var dead: Array = []
	for f in fish:
		var was_fry := not FishData.is_adult(f)
		if Game.age_fish(f, display_name(), is_breeding()):
			dead.append(int(f["id"]))
		elif was_fry and _swimmers.has(int(f["id"])):
			_swimmers[int(f["id"])].refresh_size()
	for id in dead:
		remove_fish(id)
	if not is_breeding():
		return
	if is_star():
		star_fill(not tender_info().is_empty())
	var p := breeding_plan()
	if not p["ok"]:
		breed_days = 0
		if _was_breeding:
			_was_breeding = false
			Game.notify.emit("⚠ %s has stopped breeding: %s" % [display_name(), String(p["note"]).to_lower().trim_suffix(".")])
		return
	_was_breeding = true
	if issue != "":
		return  # no breeding until it's fixed
	if dirt > Data.BREED_DIRT_LIMIT:
		if not _warned_dirty:
			_warned_dirty = true
			Game.notify.emit("⚠ %s: breeding paused, the water is too dirty. %s" % [display_name(),
				"Your Fish Keeper will clean it." if Game.staff_count("keeper") > 0 else "Hire a Fish Keeper (Staff) to clean it."])
		return  # too dirty to spawn; the count waits
	breed_days += 1
	if breed_days < breed_every():
		return
	breed_days = 0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fry: Array = []
	var females: Array = p["females"].duplicate()
	females.shuffle()
	for i in int(p["broods"]):
		var mother: Dictionary = females[i % females.size()]
		var father: Dictionary = p["males"][rng.randi() % p["males"].size()]
		fry.append_array(Genetics.brood(rng, mother, father, dirt, Game.unlocked))
	if theme == "planted" and not females.is_empty():
		fry.append(Genetics.brood(rng, females[0], p["males"][0], dirt, Game.unlocked)[0])  # plants shelter one more
	Game.add_bred(fry)
	var to_finds: int = world.house_new_finds(fry) if world != null else 0
	var to_top: int = world.house_top_fry(fry) if world != null else 0
	if world != null:
		world.call_deferred("offer_show_fry", fry)
	var names := {}
	for f in fry:
		names[FishData.full_name(f, Data.SPECIES[f["species"]]["name"])] = true
	var where := "in storage"
	if is_pair() and world != null:
		# The pair stays put; the fry go to a holding tank to grow (storage if they're full).
		var held := 0
		var left: Array = fry.filter(func(f): return Game.fish_storage.any(func(g): return int(g["id"]) == int(f["id"])))
		for f in left:
			for h in world.open_holding_tanks():
				if h.fish.size() < h.capacity():
					var got: Dictionary = Game.take_stored_fish(int(f["id"]))
					if not got.is_empty() and h.add_fish(got):
						held += 1
					elif not got.is_empty():
						Game.store_fish(got)
					break
		where = "in the holding tank" if held == left.size() else ("%d in the holding tank, %d in storage" % [held, left.size() - held] if held > 0 else "in storage: the holding tanks are full")
		if held > 0:
			world.objects_changed()
			Game.fish_changed.emit()
	if to_finds > 0:
		where += ", %d new-variety fry in your Keep Tank for new varieties" % to_finds
	if to_top > 0:
		where += ", %d top-star fry in your Keep Tank for top stars" % to_top
	Game.notify.emit("%d fry hatched: %s (%s)" % [fry.size(), ", ".join(PackedStringArray(names.keys())), where])


func info_text() -> String:
	var lines: Array[String] = []
	lines.append("Fish: %d / %d   ·   running cost $%d/month" % [fish.size(), capacity(), int(def.get("upkeep", 0))])
	if def.has("discount"):
		lines.append("Bulk Sale Tank: takes only %d★ fish or fewer, and they're always %d%% off, on top of any sale you're running." % [int(def["max_stars"]), int(def["discount"])])
	if is_showfish():
		lines.append("Show tank: your best show fish, one of each species, kept for shows. Never for sale (they still grow old, except in the Hall of Fame). When a fry is born with a show score of %d or more (the rivals' level right now), you're asked if it should go in here, or replace the fish of its species here if it scores 3 or more points higher. Your best fish here is entered in shows automatically, and comes back after." % int(Game.rival_strength()))
		for f in fish:
			var rib := int(f.get("ribbon", 0))
			lines.append("  %s: show score %d%s" % [Data.fish_label(f), int(round(Game.show_score(f))), "" if rib == 0 else ", %d ribbon%s" % [rib, "" if rib == 1 else "s"]])
		if room() == "back":
			lines.append("In the back room customers never see it. Build it in the showroom or Hall of Fame to draw customers.")
		elif world != null:
			lines.append("Draws customers: +%d%% for the shop (better fish, more people)" % int(round(world.show_bonus() * 100.0)))
	if is_top():
		lines.append("Keep tank, collecting new 4★ and 5★ fry: they come straight here, so they never get sold. They grow, but don't breed, and nothing takes them out until you move them yourself.")
	elif is_finds():
		lines.append("Keep tank, collecting new varieties: the first fish of any variety you've never bred before come straight here. They grow, but don't breed, and nothing takes them out until you move them yourself.")
	elif is_timeout():
		lines.append("Keep tank: fish wait here while you decide what to do with them. They grow, but don't breed, and nothing takes them out (not auto-stock, not branches, not sales) until you move them yourself.")
	elif is_order():
		lines.append("Keep tank, collecting market deliveries: fish you buy from the market arrive here first. Nothing takes them out (not auto-stock, not branches) until you move them yourself. Nothing breeds in here.")
	elif is_holding():
		lines.append("Fish grow here and wait for the showroom: display tanks set to auto-stock take grown fish from it. Nothing breeds in a holding tank.")
	if is_star():
		var sw := star_want
		lines.append("Star breeding: %s" % ("off. Put a ♂ and ♀ of one species in yourself, or pick a breed below and it fills itself" if sw.is_empty() else "%s%s, %s" % [
			"" if String(sw.get("variety", "")) == "" else FishData.variety(sw["species"], sw["variety"])["name"] + " ",
			Data.SPECIES[sw["species"]]["name"], "any stars" if int(sw.get("stars", 0)) <= 0 else "%d★ or better" % int(sw["stars"])]))
		var who: Dictionary = tender_info()
		lines.append("Tended by %s (Fish Keeper)" % who["name"] if not who.is_empty() else "No keeper assigned")
		lines.append("One male and one female of the same species. They're never taken for stock; their fry go to the holding tank to grow, ready for display tanks.")
	if in_hall():
		lines.append("Hall of Fame: these fish never grow old and the water never gets dirty. They aren't for sale.")
		lines.append("Prestige +%d (stars, plus 4 for each show ribbon)" % hall_prestige())
		return "\n".join(lines)
	if issue != "":
		var d: Dictionary = Data.ISSUES[issue]
		lines.append("%s %s: %s" % [d["icon"], d["name"], d["desc"]])
		if callout:
			lines.append("Someone's coming to fix it tomorrow morning.")
		elif fixer != null:
			lines.append("Your %s is on the way." % Data.STAFF[d["fixer"]]["name"])
		elif Game.staff_count(d["fixer"]) == 0:
			lines.append("No %s on the staff: hire one, or call one out." % Data.STAFF[d["fixer"]]["name"])
	var water := "clean" if dirt < Data.CLEAN_AT else ("a bit dirty" if dirt < 50.0 else ("dirty" if dirt < 75.0 else "filthy"))
	lines.append("Water: %s (%d%%)" % [water, int(dirt)])
	if dirt >= Data.CLEAN_AT and Game.staff_count("keeper") == 0:
		lines.append("Hire a Fish Keeper to clean it, or clean it yourself below.")
	if is_breeding():
		var p := breeding_plan()
		if p["ok"]:
			lines.append("%d ♂ : %d ♀  →  %d brood%s every %d days (day %d)" % [p["males"].size(), p["females"].size(),
				p["broods"], "" if p["broods"] == 1 else "s", breed_every(), breed_days])
			if dirt > Data.BREED_DIRT_LIMIT:
				lines.append("Too dirty to breed!")
		lines.append(p["note"])
		if int(p["others"]) > 0:
			lines.append("%d fish of another species won't breed here." % p["others"])
	elif not is_holding():
		lines.append("Appeal: %d  (price +%d%%)" % [int(appeal()), int(price_bonus() * 100.0)])
		if room() != "show":
			lines.append("Customers only see tanks in the showroom.")
	return "\n".join(lines)
