extends RefCounted
## Loads and places the Synty models the 3D shop is built from (Polygon Shops
## prefabs, plus the fish tank and fish from Polygon Office). Prefab colliders are
## removed: the shop adds its own simple boxes where the player needs to be stopped.

const SHOPS := "res://assets/Synty/PolygonShops/Prefabs/"
const MATERIALS := "res://assets/Synty/PolygonShops/Materials/"
const OFFICE := "res://assets/Synty/PolygonOffice/"
const CITY := "res://assets/Synty/PolygonCity/Prefabs/"
const PIRATES := "res://assets/PolygonPirates/Prefabs/"
const DUNGEON := "res://assets/PolygonDungeon/Prefabs/"

static var _scenes := {}
static var _office_body: StandardMaterial3D
static var _office_glass: StandardMaterial3D


static func _path(rel: String) -> String:
	if rel.begins_with("City/"):
		return CITY + rel.substr(5) + ".tscn"
	if rel.begins_with("Pirates/"):
		return PIRATES + rel.substr(8) + ".tscn"
	if rel.begins_with("Dungeon/"):
		return DUNGEON + rel.substr(8) + ".tscn"
	return SHOPS + rel + ".tscn"


## A fresh copy of a Polygon Shops prefab (path under Prefabs/, no extension), without colliders.
## A path starting "City/", "Pirates/" or "Dungeon/" is a prefab from that pack instead.
static func make(rel: String) -> Node3D:
	if not _scenes.has(rel):
		_scenes[rel] = load(_path(rel))
	var node: Node3D = _scenes[rel].instantiate()
	_strip(node)
	_sharpen(node)
	return node


## Make a prefab and put it in `parent` at `pos`, turned `yaw_deg` degrees about Y.
static func put(parent: Node, rel: String, pos: Vector3, yaw_deg: float = 0.0, scale: Vector3 = Vector3.ONE) -> Node3D:
	var node := make(rel)
	node.position = pos
	node.rotation_degrees.y = yaw_deg
	node.scale = scale
	parent.add_child(node)
	return node


static func _strip(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
		(node as CollisionObject3D).collision_mask = 0
	for child in node.get_children():
		if child is CollisionObject3D or child is CollisionShape3D:
			node.remove_child(child)
			child.free()
		else:
			_strip(child)


## Bounding box of every visible mesh under `node`, in the node's parent space.
static func bounds(node: Node, xf: Transform3D = Transform3D.IDENTITY) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and (node as MeshInstance3D).visible:
		out = t * (node as MeshInstance3D).get_aabb()
		first = false
	for child in node.get_children():
		var b := bounds(child, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b)
			first = false
	return out


## Scale `node` evenly so it is `height` metres tall, standing on y = 0 at its own origin.
static func fit_height(node: Node3D, height: float) -> void:
	var b := bounds(node)
	if b.size.y > 0.0:
		node.scale *= height / b.size.y


## Replace the material on every surface of every mesh under `node`.
static func paint(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, material)
	for child in node.get_children():
		paint(child, material)


## Multiply every surface's colour under `node` by `tint` (the texture shows through), so
## one model can stand in for differently coloured things. Copies are shared per material.
static var _tinted := {}


static func tint(node: Node, tint_color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(s)
				if m == null:
					m = mi.mesh.surface_get_material(s)
				if m is BaseMaterial3D:
					var key := "%d|%s" % [m.get_instance_id(), tint_color.to_html()]
					if not _tinted.has(key):
						var copy := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
						copy.albedo_color = (m as BaseMaterial3D).albedo_color * tint_color
						_tinted[key] = copy
					mi.set_surface_override_material(s, _tinted[key])
	for child in node.get_children():
		tint(child, tint_color)


## Polished gold, for prize items (shared).
static var _gold: StandardMaterial3D


static func gold() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		# Deep amber base, mostly metal, with a sheen at grazing angles: brass/gold rather
		# than lemon paint. The faint warm glow keeps the shaded sides from going brown.
		_gold.albedo_color = Color("#f0ad24")
		_gold.metallic = 0.85
		_gold.metallic_specular = 1.0
		_gold.roughness = 0.22
		_gold.rim_enabled = true
		_gold.rim = 0.6
		_gold.rim_tint = 0.9
		_gold.emission_enabled = true
		_gold.emission = Color("#4d2e05")
	return _gold


## Flat paint over every solid surface under `node` (glass stays clear), so a special
## tank is obvious at a glance. One shared material per colour.
static var _paints := {}


static func coat(node: Node, c: Color) -> void:
	var key := c.to_html()
	if not _paints.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.32  # glossy enamel paint
		m.metallic_specular = 0.6
		m.clearcoat_enabled = true
		m.clearcoat = 0.45
		m.clearcoat_roughness = 0.2
		_paints[key] = m
	_cover(node, _paints[key])


## A satin finish on a model's own materials (colours and textures kept): smoother, with a
## clear coat, so shop fittings look polished rather than chalky. Copies shared per material.
static var _polished := {}


static func polish(node: Node, roughness: float = 0.35, coat: float = 0.4) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			if not (m is BaseMaterial3D) or (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var key := "%d|%.2f|%.2f" % [m.get_instance_id(), roughness, coat]
			if not _polished.has(key):
				var c := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				c.roughness = roughness
				c.metallic_specular = 0.6
				c.clearcoat_enabled = coat > 0.0
				c.clearcoat = coat
				c.clearcoat_roughness = 0.25
				_polished[key] = c
			mi.set_surface_override_material(s, _polished[key])
	for child in node.get_children():
		polish(child, roughness, coat)


## Gold over every solid surface under `node`, leaving glass and water see-through.
static func gild(node: Node) -> void:
	_cover(node, gold())


static func _cover(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != null:
			var o := mi.material_override
			if not (o is BaseMaterial3D and (o as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				mi.material_override = mat
		elif mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(s)
				if m == null:
					m = mi.mesh.surface_get_material(s)
				if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue
				mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_cover(child, mat)


static func material(name: String) -> Material:
	return _sharpened(load(MATERIALS + name + ".tres"))


## A Synty material with its colour multiplied by `tint` (to warm up a plain surface).
static func tinted(name: String, tint: Color) -> Material:
	var m: StandardMaterial3D = (load(MATERIALS + name + ".tres") as StandardMaterial3D).duplicate()
	m.albedo_color = tint
	return _sharpened(m)


## A wallpaper: a repeating pattern pasted on in world space (1 m per repeat, whatever the
## wall model's own UVs), multiplied by the wall colour. Shared per pattern and colour.
static var _wallpapers := {}


static func wallpaper(tex_path: String, tint: Color) -> Material:
	var key := tex_path + "|" + tint.to_html()
	if not _wallpapers.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(tex_path)
		m.albedo_color = tint
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(1.0, 1.0, 1.0)
		m.roughness = 0.8
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_wallpapers[key] = m
	return _wallpapers[key]


## Anisotropic filtering on every material under `node`, so floors and walls seen at a
## low angle stay crisp instead of shimmering as you walk. Materials are shared, so each
## is only changed once.
static func _sharpen(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			_sharpened(mi.mesh.surface_get_material(s))
			_sharpened(mi.get_surface_override_material(s))
	for child in node.get_children():
		_sharpen(child)


static func _sharpened(m: Material) -> Material:
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		if b.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			b.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## A box the player (and nothing else) bumps into, with no picture.
static func solid(parent: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


# --- Polygon Office fish tank and fish ----------------------------------------------

## The tank model (cabinet, glass and water surface) with its texture applied.
## Dimensions in metres: about 1.29 wide, 0.67 deep, 1.34 tall.
static func office_tank() -> Node3D:
	var node: Node3D = load(OFFICE + "Models/SM_Prop_Fishtank_01.fbx").instantiate()
	_strip(node)
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var glassy := String(mi.name).contains("Glass") or String(mi.name).contains("FX")
		if glassy:
			mi.material_override = _glass_material()
		else:
			# Two surfaces: the wooden stand, and the frame and lid around the glass.
			mi.mesh = _empty_tank_mesh(mi.mesh)
			mi.set_surface_override_material(0, _body_material())
			if mi.mesh.get_surface_count() > 1:
				mi.set_surface_override_material(1, _trim_material())
	var player := node.find_child("AnimationPlayer", true, false)
	if player != null:
		player.free()
	return node


## The model has a little baked-in scene inside the glass (torii, kelp, driftwood). Drop every
## triangle inside the water space so only the cabinet, frame and floor remain, and the tank
## can show the decor you place instead. (Model metres; the tank is 1.29 x 1.34 x 0.67.)
static var _empty_meshes := {}
const INSIDE_MIN := Vector3(-0.575, 0.69, -0.282)
const INSIDE_MAX := Vector3(0.575, 1.24, 0.282)


static func _empty_tank_mesh(mesh: Mesh) -> Mesh:
	if _empty_meshes.has(mesh):
		return _empty_meshes[mesh]
	var out := ArrayMesh.new()
	var src := mesh as ArrayMesh
	# The stand (below the glass) and the trim (frame, lid and tank floor) become separate
	# surfaces so each can have its own finish.
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for surface in src.get_surface_count():
		var mdt := MeshDataTool.new()
		if mdt.create_from_surface(src, surface) != OK:
			continue
		for face in mdt.get_face_count():
			var ids: Array[int] = [mdt.get_face_vertex(face, 0), mdt.get_face_vertex(face, 1), mdt.get_face_vertex(face, 2)]
			var centre := (mdt.get_vertex(ids[0]) + mdt.get_vertex(ids[1]) + mdt.get_vertex(ids[2])) / 3.0
			if AABB(INSIDE_MIN, INSIDE_MAX - INSIDE_MIN).has_point(centre):
				continue
			var st := stand if centre.y < INSIDE_MIN.y - 0.03 else trim
			for id in ids:
				st.set_normal(mdt.get_vertex_normal(id))
				st.set_uv(mdt.get_vertex_uv(id))
				st.add_vertex(mdt.get_vertex(id))
	stand.commit(out)
	trim.commit(out)
	_empty_meshes[mesh] = out
	return out


## Polygon Office fish (one model, about 17 cm long, nose towards -Z) in `color`.
static func fish(color: Color) -> Node3D:
	var node: Node3D = load(OFFICE + "Models/SM_Prop_Fish_01.fbx").instantiate()
	_strip(node)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	paint(node, mat)
	var player := node.find_child("AnimationPlayer", true, false)
	if player != null:
		player.free()
	return node


static func _body_material() -> StandardMaterial3D:
	if _office_body == null:
		_office_body = StandardMaterial3D.new()
		_office_body.albedo_color = Color("#93602f")  # warm wood for the cabinet
		# Lacquered: a soft sheen and a clear coat that catches the light along the edges.
		_office_body.roughness = 0.42
		_office_body.metallic_specular = 0.6
		_office_body.clearcoat_enabled = true
		_office_body.clearcoat = 0.55
		_office_body.clearcoat_roughness = 0.25
	return _office_body


## Dark satin trim around the glass, like a real aquarium frame.
static var _office_trim: StandardMaterial3D


## A tank's wooden stand stained towards `tint` (breeding, holding and bargain tanks), the
## dark trim kept. Shared per colour.
static var _stains := {}


static func stain_tank(node: Node, tint_color: Color) -> void:
	var key := tint_color.to_html()
	if not _stains.has(key):
		var m := _body_material().duplicate() as StandardMaterial3D
		m.albedo_color = _body_material().albedo_color.lerp(tint_color, 0.45)
		_stains[key] = m
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override == null and (mi as MeshInstance3D).mesh.get_surface_count() > 1:
			(mi as MeshInstance3D).set_surface_override_material(0, _stains[key])


static func trim_material() -> StandardMaterial3D:
	return _trim_material()


static func _trim_material() -> StandardMaterial3D:
	if _office_trim == null:
		_office_trim = StandardMaterial3D.new()
		_office_trim.albedo_color = Color("#2b3038")
		_office_trim.roughness = 0.38
		_office_trim.metallic = 0.1
		_office_trim.metallic_specular = 0.45
		_office_trim.clearcoat_enabled = true
		_office_trim.clearcoat = 0.25
		_office_trim.clearcoat_roughness = 0.3
	return _office_trim


static func _glass_material() -> StandardMaterial3D:
	if _office_glass == null:
		_office_glass = StandardMaterial3D.new()
		_office_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_office_glass.albedo_color = Color(0.55, 0.82, 0.92, 0.14)
		_office_glass.roughness = 0.03  # clean glass: crisp highlights and sky reflections
		_office_glass.metallic_specular = 1.0
		_office_glass.rim_enabled = true  # a faint bright edge so the panes read as glass
		_office_glass.rim = 0.35
		_office_glass.rim_tint = 0.2
		_office_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _office_glass
