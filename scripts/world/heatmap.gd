extends Node3D
## The customer heatmap: seconds shoppers spent on each half-metre square of the shop, this
## month and last, split into walking, browsing and waiting at the till. Drawn as a sheet just
## above the floor (over the build grid and rugs, under everything else). Customers call add()
## as they go; the sheet only costs anything while it's shown.
## Squares cover the whole lot, so they stay put as the shop grows.

const L := preload("res://scripts/world/layout.gd")

enum { WALK, BROWSE, WAIT, ALL }

const CELL := 0.5
const NX := int(L.LOT.size.x / CELL)
const NZ := int(L.LOT.size.y / CELL)
## Seconds between redraws while shown.
const REFRESH := 0.5
## Just above rugs (0.032).
const HEIGHT := 0.036
## Quiet to busy. It gets steadily lighter, so it reads without telling the hues apart.
const RAMP: Array[Color] = [Color("#181a3e"), Color("#4a227a"), Color("#9e2c7e"), Color("#e25258"), Color("#fa963c"), Color("#ffe26e")]

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform sampler2D heat : filter_linear, repeat_disable;
uniform vec3 ramp[6] : source_color;
uniform vec4 lot;
uniform float cap = 1.0;
varying vec2 floor_uv;

void vertex() {
	floor_uv = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - lot.xy) / lot.zw;
}

void fragment() {
	// Shoppers stop on exact points: soften them into spots.
	vec2 px = 1.3 / vec2(textureSize(heat, 0));
	float h = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			float w = (x == 0 ? 0.5 : 0.25) * (y == 0 ? 0.5 : 0.25);
			h += w * texture(heat, floor_uv + vec2(float(x), float(y)) * px).r;
		}
	}
	float t = pow(clamp(h / cap, 0.0, 1.0), 0.55);
	float q = t * 5.0;
	int i = min(int(q), 4);
	ALBEDO = mix(ramp[i], ramp[i + 1], q - float(i));
	ALPHA = 0.84 + 0.08 * t;  // high, or pale floors wash the colours out
}
"""

var view := ALL
var last_month := false

## Seconds per square, by WALK, BROWSE, WAIT and ALL (their sum).
var _now: Array[PackedFloat32Array] = []
var _last: Array[PackedFloat32Array] = []
var _material: ShaderMaterial
var _texture: ImageTexture
var _refresh_t := 0.0


func _ready() -> void:
	_now = _blank()
	_last = _blank()
	_texture = ImageTexture.create_from_image(_image(_now[ALL]))
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.render_priority = -1  # under the build grid, selection marks and glass
	_material.set_shader_parameter("heat", _texture)
	_material.set_shader_parameter("ramp", PackedColorArray(RAMP))
	_material.set_shader_parameter("lot", Vector4(L.LOT.position.x, L.LOT.position.y, L.LOT.size.x, L.LOT.size.y))
	visible = false
	fit()


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		refresh()


## A shopper spent `seconds` at `p` doing `what`.
func add(what: int, p: Vector3, seconds: float) -> void:
	var x := floori((p.x - L.LOT.position.x) / CELL)
	var z := floori((p.z - L.LOT.position.y) / CELL)
	if x < 0 or z < 0 or x >= NX or z >= NZ:
		return  # out on the pavement
	_now[what][z * NX + x] += seconds
	_now[ALL][z * NX + x] += seconds


func set_shown(on: bool) -> void:
	visible = on
	if on:
		refresh()


func show_view(p_view: int, p_last_month: bool) -> void:
	view = p_view
	last_month = p_last_month
	refresh()


func refresh() -> void:
	_refresh_t = REFRESH
	var img := _image((_last if last_month else _now)[view])
	_material.set_shader_parameter("cap", _busy_level(img))
	_texture.update(img)


## A month has ended: this month becomes last month.
func roll() -> void:
	_last = _now
	_now = _blank()


## One sheet for the showroom and one for the Hall of Fame, to fit the shop as it is now.
func fit() -> void:
	for c in get_children():
		c.queue_free()
	var rooms: Array[Rect2] = [L.showroom()]
	if L.has_hall:
		rooms.append(L.hall())
	for r in rooms:
		var plane := PlaneMesh.new()
		plane.size = r.size
		var sheet := MeshInstance3D.new()
		sheet.mesh = plane
		sheet.material_override = _material
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.position = Vector3(r.get_center().x, HEIGHT, r.get_center().y)
		add_child(sheet)


## The Hall of Fame moved from `from` by `shift` metres: what happened in it goes along.
func move_area(from: Rect2, shift: float) -> void:
	var x0 := roundi((from.position.x - L.LOT.position.x) / CELL)
	var x1 := roundi((from.end.x - L.LOT.position.x) / CELL)
	var z0 := roundi((from.position.y - L.LOT.position.y) / CELL)
	var z1 := roundi((from.end.y - L.LOT.position.y) / CELL)
	var by := roundi(shift / CELL)
	for month in [_now, _last]:
		for layer in month.size():
			var cells: PackedFloat32Array = month[layer]
			for z in range(z0, z1):
				var row := cells.slice(z * NX + x0, z * NX + x1)
				for i in row.size():
					cells[z * NX + x0 + i] = 0.0
				for i in row.size():
					cells[z * NX + x0 + by + i] = row[i]
			month[layer] = cells


## For the save file: each layer packed small, as text.
func to_save() -> Dictionary:
	return {"now": _pack(_now), "last": _pack(_last)}


func restore(d: Dictionary) -> void:
	_now = _unpack(d.get("now", []))
	_last = _unpack(d.get("last", []))


static func _blank() -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for i in ALL + 1:
		var cells := PackedFloat32Array()
		cells.resize(NX * NZ)
		out.append(cells)
	return out


## Half floats, because browsers can't smooth full ones on every device.
static func _image(cells: PackedFloat32Array) -> Image:
	var img := Image.create_from_data(NX, NZ, false, Image.FORMAT_RF, cells.to_byte_array())
	img.convert(Image.FORMAT_RH)
	return img


## The seconds that count as "busy" (full brightness): nearly the busiest of the squares
## anyone used, so one spot doesn't leave the rest dark.
static func _busy_level(img: Image) -> float:
	var small := img.duplicate() as Image
	small.convert(Image.FORMAT_RF)
	small.shrink_x2()
	var cells := small.get_data().to_float32_array()
	cells.sort()
	var top := cells[-1]
	var used := cells.bsearch(maxf(top * 0.01, 0.05))
	if used >= cells.size():
		return 1.0
	return maxf(cells[used + int((cells.size() - used) * 0.97)], 0.5)


static func _pack(month: Array[PackedFloat32Array]) -> Array:
	var out: Array = []
	for i in ALL:  # ALL is added up again on loading
		out.append(Marshalls.raw_to_base64(_image(month[i]).get_data().compress(FileAccess.COMPRESSION_DEFLATE)))
	return out


static func _unpack(packed: Array) -> Array[PackedFloat32Array]:
	var out := _blank()
	if packed.size() != ALL:
		return out  # a save from before the heatmap
	var size := NX * NZ * 2
	for i in ALL:
		var raw := Marshalls.base64_to_raw(String(packed[i])).decompress(size, FileAccess.COMPRESSION_DEFLATE)
		if raw.size() != size:
			return _blank()
		var img := Image.create_from_data(NX, NZ, false, Image.FORMAT_RH, raw)
		img.convert(Image.FORMAT_RF)
		out[i] = img.get_data().to_float32_array()
		for c in out[i].size():
			out[ALL][c] += out[i][c]
	return out
