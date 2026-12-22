extends StaticBody3D
## Anything built in the shop: a tank, shelf, counter or piece of decor. Occupies a
## rectangle of floor (its footprint) and can be moved, turned in quarter turns and sold.
## The front of every model faces local +Z: that's where customers stand to look at it.
## A "ghost" copy (no collision, see-through) follows the mouse while placing.

const Data := preload("res://scripts/data.gd")
const Synty := preload("res://scripts/lib/synty.gd")
const L := preload("res://scripts/world/layout.gd")

## Kinds people stand in front of to use (customers browse, staff clean and stock, the till):
## they need room in front and show a front arrow while being placed or when selected.
const FRONT_KINDS := ["tank", "breeding", "holding", "shelf", "counter", "bowls", "trophies"]

## Layer 1: blocks people (navigation is baked from it). Layer 2: clickable.
const LAYER_SOLID := 1
const LAYER_PICK := 2

var item_id := ""
var def: Dictionary = {}
var rot := 0
var ghost := false
## The main scene (for appeal, the counter and so on); set by the world.
var world: Node
var model: Node3D
## Shoppers who looked at this and things they bought from it: [visits, sold] this month, then
## last month (shown with the heatmap).
var traffic: Array = [0, 0, 0, 0]

var _select_mark: MeshInstance3D
var _arrow: MeshInstance3D
var _ghost_ok: StandardMaterial3D
var _ghost_bad: StandardMaterial3D
## A pedestal's turning topper.
var _spin: Node3D


func setup(id: String, p_ghost: bool = false) -> void:
	item_id = id
	def = Data.ITEMS[id]
	ghost = p_ghost
	name = id
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	_build_model()
	if ghost:
		collision_layer = 0
		collision_mask = 0
		_ghost_ok = _ghost_material(Color(0.3, 1.0, 0.5, 0.45))
		_ghost_bad = _ghost_material(Color(1.0, 0.3, 0.25, 0.45))
		set_valid(true)
		_show_arrow(true)
	else:
		collision_mask = 0
		collision_layer = LAYER_PICK if def.get("walkable", false) else (LAYER_SOLID | LAYER_PICK)
		var size: Vector2 = def["size"]
		var h := float(def.get("height", 1.0))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, maxf(h, 0.1) if not def.get("walkable", false) else 0.05, size.y)
		shape.shape = box
		shape.position.y = box.size.y * 0.5
		add_child(shape)
	if _spin == null:
		set_process(false)
	_after_setup()


## Kinds override this to add their own bits (fish, stock, signs).
func _after_setup() -> void:
	pass


func display_name() -> String:
	return def["name"]


## Text for the info panel.
func info_text() -> String:
	return ""


func size2() -> Vector2:
	var s: Vector2 = def["size"]
	return Vector2(s.y, s.x) if rot % 2 == 1 else s


func rect_at(p: Vector3) -> Rect2:
	var s := size2()
	return Rect2(Vector2(p.x, p.z) - s * 0.5, s)


func rect() -> Rect2:
	return rect_at(position)


func set_rot(r: int) -> void:
	rot = posmod(r, 4)
	rotation.y = -rot * PI * 0.5


func room() -> String:
	return L.room_at(Vector2(position.x, position.z))


## World direction the front faces.
func front() -> Vector3:
	return global_transform.basis.z.normalized()


## Where a customer stands to look at this.
func visit_point() -> Vector3:
	var depth: float = (def["size"] as Vector2).y
	return global_position + front() * (depth * 0.5 + 0.6)


func set_valid(ok: bool) -> void:
	_paint_ghost(model, _ghost_ok if ok else _ghost_bad)


func set_selected(on: bool) -> void:
	if on and _select_mark == null:
		_select_mark = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = (def["size"] as Vector2) + Vector2(0.3, 0.3)
		_select_mark.mesh = plane
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.85, 0.2, 0.45)
		_select_mark.material_override = m
		_select_mark.position.y = 0.03
		add_child(_select_mark)
	if _select_mark != null:
		_select_mark.visible = on
	_show_arrow(on)


func has_front() -> bool:
	return def["kind"] in FRONT_KINDS


## A flat yellow arrow on the floor pointing out of the front (where people stand).
func _show_arrow(on: bool) -> void:
	if not has_front():
		return
	if on and _arrow == null:
		var depth: float = (def["size"] as Vector2).y
		var z0 := depth * 0.5 + 0.1
		# Stem then head, as triangles on the floor (x across, z forward).
		var pts := PackedVector2Array([
			Vector2(-0.1, z0), Vector2(0.1, z0), Vector2(0.1, z0 + 0.3),
			Vector2(-0.1, z0), Vector2(0.1, z0 + 0.3), Vector2(-0.1, z0 + 0.3),
			Vector2(-0.28, z0 + 0.3), Vector2(0.28, z0 + 0.3), Vector2(0.0, z0 + 0.65),
		])
		var verts := PackedVector3Array()
		for v in pts:
			verts.append(Vector3(v.x, 0.0, v.y))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.82, 0.15, 0.95)
		m.no_depth_test = true  # seen through the ghost and the furniture itself
		m.render_priority = 10
		_arrow = MeshInstance3D.new()
		_arrow.name = "FrontArrow"
		_arrow.mesh = mesh
		_arrow.material_override = m
		_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrow.position.y = 0.04
		add_child(_arrow)
	if _arrow != null:
		_arrow.visible = on


## What a removed object gives back.
func refund() -> int:
	return int(def["cost"]) / 2


## Called when sold or moved away from the shop: hand back anything inside.
func on_removed() -> void:
	pass


func _paint_ghost(node: Node, mat: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_override = mat
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_paint_ghost(c, mat)


func _ghost_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = false
	return m


# --- Models ---------------------------------------------------------------------------

func _build_model() -> void:
	var size: Vector2 = def["size"]
	if def["kind"] == "pedestal":
		_build_pedestal()
		return
	match def.get("base", item_id):
		"plant":
			var pot := Synty.put(model, "Props/SM_Prop_Planter_Vase_01", Vector3.ZERO, 0.0, Vector3(0.55, 0.55, 0.55))
			pot.name = "Pot"
			Synty.put(model, "Environments/SM_Env_Plant_01", Vector3(0, 0.5, 0), 0.0, Vector3(0.36, 0.9, 0.36))
		"fig_tree":
			var pot := Synty.put(model, "Props/SM_Prop_Planter_Vase_01", Vector3.ZERO, 0.0, Vector3(1.0, 1.0, 1.0))
			pot.name = "Pot"
			Synty.put(model, "Environments/SM_Env_Plant_01", Vector3(0, 0.85, 0), 0.0, Vector3(0.75, 1.7, 0.75))
		"wishlist":
			_build_wishlist()
		"rug":
			var rug := Synty.make("Buildings/SM_Bld_Base_Floor_01")
			model.add_child(rug)
			Synty.paint(rug, Synty.material("Building_Mats/PolygonShops_Mat_Carpet_01_mat"))
			fit(rug, size, 0.02, true)
			rug.position.y = 0.012
		_:
			if def.has("model"):
				var node := Synty.make(def["model"])
				model.add_child(node)
				fit(node, size)
				if def["kind"] == "shelf":
					Synty.polish(node, 0.3, 0.5)  # powder-coated metal and smooth boards
					_shelf_trim(node, size)
				if def["kind"] == "counter":
					var top := Synty.bounds(model).end.y
					Synty.put(model, "Props/SM_Prop_Shop_Cash_Register_02", Vector3(0.55, top, -0.1), 180.0)
					Synty.put(model, "Props/SM_Prop_Shop_Payment_Terminal_01", Vector3(-0.2, top, 0.15), 180.0)
	if def.get("gold", false):
		Synty.paint(model, Synty.gold())
	elif def.has("paint") and def["kind"] != "tank":
		Synty.coat(model, def["paint"])
	elif def.has("tint") and def["kind"] != "tank":
		Synty.tint(model, def["tint"])


## A shop-fitting finish for a shelf unit: a dark satin back panel and base plinth (the same
## trim as the tanks), so it reads as a proper store fixture.
func _shelf_trim(node: Node3D, size: Vector2) -> void:
	var h: float = Synty.bounds(node).size.y
	var parts := [
		[Vector3(size.x, h * 0.96, 0.03), Vector3(0, h * 0.48, -size.y * 0.5 + 0.02)],
		[Vector3(size.x * 0.98, 0.06, size.y * 0.92), Vector3(0, 0.03, 0)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = p[0]
		mi.mesh = box
		mi.position = p[1]
		mi.material_override = Synty.trim_material()
		model.add_child(mi)


## A prize pedestal: a marble plinth with a plaque, and a gold trophy or a fish statue on top
## that slowly turns.
func _build_pedestal() -> void:
	var marble := StandardMaterial3D.new()
	marble.albedo_color = Color("#ece8e0")
	marble.roughness = 0.35
	var h := float(def["height"]) - 0.55
	_pbox(Vector3(0.72, 0.12, 0.72), Vector3(0, 0.06, 0), marble)
	_pbox(Vector3(0.5, h - 0.2, 0.5), Vector3(0, 0.12 + (h - 0.2) * 0.5, 0), marble)
	_pbox(Vector3(0.64, 0.1, 0.64), Vector3(0, h - 0.03, 0), marble)
	_pbox(Vector3(0.34, 0.12, 0.02), Vector3(0, h * 0.55, 0.255), Synty.gold())  # plaque
	var spin := Node3D.new()
	spin.name = "Topper"
	spin.position = Vector3(0, h + 0.02, 0)
	model.add_child(spin)
	if def.get("topper", "") == "cup":
		var WallAward: GDScript = load("res://scripts/world/wall_award.gd")
		var t: Node3D = WallAward.make_trophy({"place": int(def.get("place", 1)), "grand": def.get("grand", false)}, 0.55)
		spin.add_child(t)
	else:
		var f := Synty.fish(def.get("color", Data.GOLD))
		var b := Synty.bounds(f)
		# A leaping fish: big, puffed out sideways (the model is flat) and nose up.
		var s := 0.75 / maxf(0.01, maxf(b.size.x, b.size.z))
		f.scale = Vector3(s * 2.6, s, s)
		f.position = Vector3(-(b.position.x + b.size.x * 0.5) * s * 2.6, -(b.position.y + b.size.y * 0.5) * s, -(b.position.z + b.size.z * 0.5) * s)
		var leap := Node3D.new()
		leap.position = Vector3(0, 0.38, 0)
		leap.rotation_degrees.x = 40.0
		spin.add_child(leap)
		var m := StandardMaterial3D.new()
		m.albedo_color = def.get("color", Data.GOLD)
		m.metallic = 0.8
		m.roughness = 0.3
		if def.get("glow", false):
			m.emission_enabled = true
			m.emission = def.get("color", Data.GOLD)
			m.emission_energy_multiplier = 0.8
		Synty.paint(f, m)
		leap.add_child(f)
		_pbox(Vector3(0.05, 0.3, 0.05), Vector3(0, h + 0.15, 0), Synty.gold())
	_spin = spin
	set_process(not ghost)


func _process(delta: float) -> void:
	if _spin != null:
		_spin.rotation.y = fmod(_spin.rotation.y + delta * 0.7, TAU)


func _pbox(s: Vector3, at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.position = at
	mi.material_override = m
	model.add_child(mi)


## Scale `node` evenly to fit inside `size` (x by z) and stand it centred on the origin.
## `stretch`: fill the footprint exactly instead (flat things like rugs).
static func fit(node: Node3D, size: Vector2, height: float = -1.0, stretch: bool = false) -> void:
	node.scale = Vector3.ONE
	node.position = Vector3.ZERO
	var b := Synty.bounds(node)
	if b.size.x <= 0.0 or b.size.z <= 0.0:
		return
	var s := Vector3.ONE * minf(size.x / b.size.x, size.y / b.size.z)
	if stretch:
		s = Vector3(size.x / b.size.x, 1.0 if height < 0.0 or b.size.y <= 0.0 else height / b.size.y, size.y / b.size.z)
	node.scale = s
	node.position = Vector3(-(b.position.x + b.size.x * 0.5) * s.x, -b.position.y * s.y, -(b.position.z + b.size.z * 0.5) * s.z)



# --- Wishlist board ----------------------------------------------------------------------

var _wish: Label3D


## A notice board on two legs listing the species customers asked for and didn't find.
func _build_wishlist() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#8a5a32")
	var cork := StandardMaterial3D.new()
	cork.albedo_color = Color("#d9b27a")
	for x in [-0.5, 0.5]:
		_pbox(Vector3(0.06, 1.9, 0.06), Vector3(x, 0.95, 0), wood)
	_pbox(Vector3(1.2, 0.95, 0.06), Vector3(0, 1.4, 0), wood)
	_pbox(Vector3(1.1, 0.85, 0.02), Vector3(0, 1.4, 0.04), cork)
	_wish = Label3D.new()
	_wish.position = Vector3(0, 1.4, 0.06)
	_wish.pixel_size = 0.0028
	_wish.font_size = 40
	_wish.outline_size = 0
	_wish.modulate = Color("#2a1a0a")
	_wish.width = 360.0
	_wish.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	model.add_child(_wish)
	_update_wishlist()
	if not ghost:
		Game.day_passed.connect(_update_wishlist)


func _update_wishlist() -> void:
	if _wish == null:
		return
	var missed: Dictionary = Game.stats.get("missed_species", {})
	if missed.is_empty():
		missed = Game.last_report.get("missed_species", {})
	var keys := missed.keys()
	keys.sort_custom(func(a, b): return missed[a] > missed[b])
	var lines: Array = ["WISHLIST"]
	for k in keys.slice(0, 4):
		lines.append("%s  x%d" % [Data.SPECIES[k]["name"], int(missed[k])])
	if keys.is_empty():
		lines.append("Everyone found\nwhat they wanted!")
	_wish.text = "\n".join(PackedStringArray(lines))
