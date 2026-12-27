class_name PoolWater
extends MeshInstance3D
## Horizontal surface, centred on the node. Inputs are world coordinates.
const STEP := 0.5
const LIMIT := 4
const LIFETIME := 1.65
@export var size := Vector2(6.0, 4.0)
var _water := ShaderMaterial.new()
var _rings := PackedVector4Array()
var _cursor := 0


func _init() -> void:
	_water.shader = preload("res://shaders/psx_water.gdshader")
	_rings.resize(LIMIT)
	_water.set_shader_parameter("rings", _rings)
	material_override = _water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.1
	set_process(false)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = maxi(0, ceili(size.x / STEP) - 1)
	plane.subdivide_depth = maxi(0, ceili(size.y / STEP) - 1)
	mesh = plane


## Call again if the set of nearby fires changes.
func set_fires(points: PackedVector3Array) -> void:
	var nearest := Array(points)
	var center := global_position if is_inside_tree() else position
	nearest.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return center.distance_squared_to(a) < center.distance_squared_to(b))
	var lights := PackedVector3Array(nearest.slice(0, LIMIT))
	_water.set_shader_parameter("fire_count", lights.size())
	lights.resize(LIMIT)
	_water.set_shader_parameter("fires", lights)


func splash(point: Vector3, strength := 1.0) -> void:
	var local := to_local(point)
	if absf(local.x) > size.x * 0.5 or absf(local.z) > size.y * 0.5 or strength <= 0.0:
		return
	_rings[_cursor] = Vector4(point.x, point.z, 0.0, minf(strength, 2.0))
	_cursor = (_cursor + 1) % LIMIT
	_water.set_shader_parameter("rings", _rings)
	set_process(true)


func _process(delta: float) -> void:
	var active := false
	for i in LIMIT:
		var r := _rings[i]
		if r.w > 0.0:
			r.z += delta / LIFETIME
			if r.z >= 1.0:
				r = Vector4.ZERO
			else:
				active = true
			_rings[i] = r
	_water.set_shader_parameter("rings", _rings)
	set_process(active)
