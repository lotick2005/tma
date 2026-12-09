extends SceneTree
## Полировка демо 12: дыры в процедурных мешах PropLibrary (scripts/prop_library.gd, _make_<вид>).
## Запуск: <godot> --headless --path . -s tools/tests/mesh_holes.gd
## Для каждого меша: вершины сварены по позиции (1 мм), рёбра, у которых только один треугольник, — край (дыра или
## открытая плоскость). Плоские вещи (ткань, пятна, полотна) открыты нарочно — у них материал без отсечения граней.
## Печатает виды с краями: число краевых рёбер и их длину; итог — «ДЫРЫ: видов N».


func _initialize() -> void:
	var names: Array[String] = []
	for m in (load("res://scripts/prop_library.gd") as Script).get_script_method_list():
		var n: String = m.name
		if n.begins_with("_make_") and m.args.is_empty():
			names.append(n.substr(6))
	names.sort()
	var bad := 0
	for kind in names:
		var mesh: Mesh = Callable(PropLibrary, "_make_" + kind).call()
		if mesh == null:
			continue
		var edges := {}
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(v.size())
				for i in v.size():
					idx[i] = i
			for t in range(0, idx.size() - 2, 3):
				var k := [_q(v[idx[t]]), _q(v[idx[t + 1]]), _q(v[idx[t + 2]])]
				if k[0] == k[1] or k[1] == k[2] or k[0] == k[2]:
					continue
				for e in 3:
					var a: Vector3i = k[e]
					var b: Vector3i = k[(e + 1) % 3]
					var key := [a, b] if (a.x < b.x or (a.x == b.x and (a.y < b.y or (a.y == b.y and a.z < b.z)))) else [b, a]
					edges[key] = edges.get(key, 0) + 1
		var open := 0
		var length := 0.0
		for key: Array in edges:
			if edges[key] == 1:
				open += 1
				length += Vector3(key[0] - key[1]).length() * 0.001
		if open > 0:
			bad += 1
			print("  %-26s краевых рёбер %4d, длина %.2f м" % [kind, open, length])
	print("ДЫРЫ: видов %d из %d" % [bad, names.size()])
	quit()


func _q(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))
