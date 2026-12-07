extends "res://scripts/world/placeable.gd"
## A low tiled pool where the fish in storage swim, so you can see how much is in there.
## Storage itself has no limit and is the same list either way (Fish > Storage); the pool
## just shows it. Click it to move fish out (the HUD opens Fish > Storage).

const FishSwim := preload("res://scripts/world/fish_swim.gd")
const BuildUtil := preload("res://scripts/lib/build_util.gd")
const FishData := preload("res://scripts/fish_data.gd")

## Most fish shown swimming at once (the sign gives the full count).
const SHOWN := 24
const RIM := 0.12

var _swim: Node3D
var _sign: Label3D
var _shown_key := ""


func _build_model() -> void:
	var size: Vector2 = def["size"]
	var w := size.x
	var d := size.y
	var h := float(def["height"])
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color("#e9eef0")
	rim.roughness = 0.5
	var lining := StandardMaterial3D.new()
	lining.albedo_color = Color("#3f9ccc")
	lining.roughness = 0.4
	# Walls round the edge, a blue lining inside, and see-through water nearly to the top.
	_box(Vector3(w, h, RIM), Vector3(0, h * 0.5, -d * 0.5 + RIM * 0.5), rim)
	_box(Vector3(w, h, RIM), Vector3(0, h * 0.5, d * 0.5 - RIM * 0.5), rim)
	_box(Vector3(RIM, h, d - RIM * 2.0), Vector3(-w * 0.5 + RIM * 0.5, h * 0.5, 0), rim)
	_box(Vector3(RIM, h, d - RIM * 2.0), Vector3(w * 0.5 - RIM * 0.5, h * 0.5, 0), rim)
	_box(Vector3(w - RIM * 2.0, 0.06, d - RIM * 2.0), Vector3(0, 0.03, 0), lining)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.35, 0.75, 0.95, 0.35)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wm := _box(Vector3(w - RIM * 2.0, h * 0.8, d - RIM * 2.0), Vector3(0, 0.06 + h * 0.4, 0), water)
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swim = Node3D.new()
	_swim.name = "Swimmers"
	model.add_child(_swim)
	if ghost:
		return
	_sign = BuildUtil.label(self, "", Vector3(0, h + 0.5, 0), 0.0045)
	BuildUtil.hideable(_sign)
	_sign.modulate = Color("#9fe0ff")
	refresh.call_deferred()  # once it's in the shop
	Game.fish_changed.connect(refresh)


func _box(s: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	model.add_child(mi)
	return mi


## Show the stored fish (up to SHOWN) and the count. Skips the rebuild if nothing changed.
func refresh() -> void:
	if _swim == null or not is_inside_tree():
		return
	var list: Array = Game.fish_storage.slice(0, SHOWN)
	var key := "%d|%s" % [Game.fish_storage.size(), ",".join(PackedStringArray(list.map(func(f): return str(f["id"]) + ("a" if FishData.is_adult(f) else "f"))))]
	if _sign != null:
		var n := Game.fish_storage.size()
		_sign.text = "Storage: empty" if n == 0 else "Storage: %d fish%s" % [n, "" if n <= SHOWN else " (%d shown)" % SHOWN]
	if key == _shown_key:
		return
	_shown_key = key
	for c in _swim.get_children():
		c.free()
	var size: Vector2 = def["size"]
	var h := float(def["height"])
	# Swimmers are scaled down, so their box is in the scaled-up space of each holder.
	var s := 1.0
	var half := Vector3((size.x * 0.5 - RIM - 0.12) / s, 0.0, (size.y * 0.5 - RIM - 0.1) / s)
	var bounds := AABB(Vector3(-half.x, 0.2 / s, -half.z), Vector3(half.x * 2.0, (h * 0.6) / s, half.z * 2.0))
	for f in list:
		var holder := Node3D.new()
		holder.scale = Vector3.ONE * s
		_swim.add_child(holder)
		var swimmer := FishSwim.new()
		holder.add_child(swimmer)
		swimmer.setup(f, bounds)


func refund() -> int:
	return 0


func info_text() -> String:
	var n := Game.fish_storage.size()
	return "Storage Pool\nYour stored fish swim here: %d in storage. Customers can't buy them. Click Move fish out (or Fish > Storage) to put them in a tank." % n
