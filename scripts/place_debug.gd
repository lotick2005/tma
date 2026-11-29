class_name PlaceDebug
extends RefCounted
## Отладка расстановщика (панель 0, полировка демо 6): габариты всех предметов (зелёные коробки — по реестру
## PropRegistry) и точки опоры тел (жёлтые крестики: голова, кисти, ступни; красный — таз; CorpsePlacer.debug_points).
## Линии рисуются поверх всего (без глубины), одним мешем.

const BOXES := "DebugPropBoxes"
const POINTS := "DebugCorpsePoints"


## Показать / спрятать габариты предметов под узлом parent (уровень).
static func show_boxes(parent: Node, on: bool) -> void:
	_put(parent, BOXES, on, func(im: ImmediateMesh) -> void:
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		for it: Array in PropRegistry.items():
			var xf: Transform3D = it[1]
			var ab: AABB = it[2]
			var c := []
			for i in 8:
				c.append(xf * (ab.position + ab.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
			for e: Vector2i in [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3),
					Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]:
				im.surface_set_color(Color(0.3, 1.0, 0.4))
				im.surface_add_vertex(c[e.x])
				im.surface_set_color(Color(0.3, 1.0, 0.4))
				im.surface_add_vertex(c[e.y])
		im.surface_end())


## Показать / спрятать точки опоры тел.
static func show_points(parent: Node, on: bool) -> void:
	_put(parent, POINTS, on, func(im: ImmediateMesh) -> void:
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		for pt: Array in CorpsePlacer.debug_points:
			var p: Vector3 = pt[0]
			var col: Color = pt[1]
			for d: Vector3 in [Vector3(0.08, 0, 0), Vector3(0, 0.08, 0), Vector3(0, 0, 0.08)]:
				im.surface_set_color(col)
				im.surface_add_vertex(p - d)
				im.surface_set_color(col)
				im.surface_add_vertex(p + d)
		im.surface_end())


static func is_shown(parent: Node, node_name: String) -> bool:
	var n := parent.get_node_or_null(node_name)
	return n != null and n.visible


static func _put(parent: Node, node_name: String, on: bool, fill: Callable) -> void:
	var mi := parent.get_node_or_null(node_name) as MeshInstance3D
	if not on:
		if mi:
			mi.queue_free()
		return
	if mi:
		return
	var im := ImmediateMesh.new()
	fill.call(im)
	mi = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = im
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
