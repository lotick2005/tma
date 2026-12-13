class_name PickGlints
extends Node
## Ключи дают самостоятельный металлический блик до 5 м. У предметов для броска
## обычный блик зависит от лампы, без неё остаётся слабый пульс вблизи.
## Каждому предмету — своя копия материала (общий атлас светился бы целиком).
## Черепки, которые получились из разбитого кувшина, не светятся — только то, что положено на уровне.

## Со светильником: с какого расстояния, м, и подсветка вплотную (0..1).
const RANGE := 4.0
const LAMP_MAX := 0.32
## Без светильника: пульс ближе DARK_RANGE м, в пике — DARK_MAX.
const DARK_RANGE := 2.5
const DARK_MAX := 0.14
## Медленный пульс, с (у каждого предмета своя фаза), и цвет блика.
const PULSE_PERIOD := 2.8
const TINT := Color(1.0, 0.82, 0.55)
## Цвет подсветки умножается на цвет поверхности: тёмная глина светилась бы втрое слабее светлого камня.
const GAIN := 2.2
## «Подсказка один раз» (первый святой): этот блик сильнее и виден дальше.
const HINT_RANGE := 7.0
const HINT_MAX := 0.6

## [GeometryInstance3D, ShaderMaterial, сила (1 — обычный, >1 — подсказка), ключ]
var _items: Array = []
var _t := 0.0


## Добавить блик предмету (узел с мешем или PhysProp — тогда его меш). strong — подсказка (виден дальше и ярче).
func add(node: Node, strong := false, key := false) -> void:
	var mi := _mesh_of(node)
	if mi == null:
		return
	for it: Array in _items:
		if is_instance_valid(it[0]) and it[0] == mi:
			it[2] = 2.0 if strong else 1.0
			return
	var src: Material = mi.material_override
	if src == null and mi.mesh and mi.mesh.get_surface_count() > 0:
		src = mi.mesh.surface_get_material(0)
	if not src is ShaderMaterial:
		return
	var m := (src as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("self_illum_color", TINT * GAIN)
	m.set_shader_parameter("self_illum", 0.0)
	mi.material_override = m
	_items.append([mi, m, 2.0 if strong else 1.0, key])


## Подсказка кончилась: блик предмета — обычный.
func weaken(node: Node) -> void:
	var mi := _mesh_of(node)
	for it: Array in _items:
		if is_instance_valid(it[0]) and it[0] == mi:
			it[2] = 1.0


func _mesh_of(node: Node) -> GeometryInstance3D:
	if node == null or not is_instance_valid(node):
		return null
	if node is MeshInstance3D:
		return node
	for c in node.get_children():
		if c is MeshInstance3D and not c is BlobShadow:
			return c
	return null


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var lamp := GameState.lamp_out
	var flicker := 0.8 + 0.2 * sin(_t * 9.3) * sin(_t * 3.7 + 1.0)
	var i := 0
	while i < _items.size():
		var it: Array = _items[i]
		if not is_instance_valid(it[0]):
			_items.remove_at(i)
			continue
		var mi: GeometryInstance3D = it[0]
		var d := cam.global_position.distance_to(mi.global_position)
		var pulse := 0.5 + 0.5 * sin(_t * TAU / PULSE_PERIOD + i * 2.3)
		var k := 0.0
		if it[3]:
			# Блик металла не зависит от освещения текстуры или наличия лампы.
			var gleam := (0.32 + 0.64 * pow(pulse, 5.0)) * (1.0 - smoothstep(2.4, 5.0, d))
			(it[1] as ShaderMaterial).set_shader_parameter("key_glint", gleam)
		elif it[2] > 1.0:
			k = HINT_MAX * (0.55 + 0.45 * pulse) * (1.0 - smoothstep(HINT_RANGE * 0.6, HINT_RANGE, d))
		elif lamp and d < RANGE:
			k = LAMP_MAX * (0.45 + 0.55 * pulse) * flicker * (1.0 - smoothstep(RANGE * 0.5, RANGE, d))
		elif d < DARK_RANGE:
			k = DARK_MAX * pulse * pulse * (1.0 - d / DARK_RANGE)
		(it[1] as ShaderMaterial).set_shader_parameter("self_illum", k)
		i += 1
