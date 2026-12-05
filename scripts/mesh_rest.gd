class_name MeshRest
extends RefCounted
## «Посадка» меша предмета на пол (полировка демо 7, п. 2): чтобы видимая модель стояла, а не висела и не тонула.
## Применяется в PropLibrary.mesh() ко всему, что стоит или лежит (на полу, столе, полке, крыше):
##  1. то, что лежит на боку (реестр: settle — шлем, опрокинутая жаровня), поворачивается в устойчивое положение
##     рядом с авторским (наклон до MAX_TILT, по минимуму высоты центра масс над нижней точкой: как легла бы сама);
##     стоящее (кувшин, мешок) не поворачивается: у круглого дна такого минимума нет, его бы опрокинуло;
##  2. каждая часть, которая касается земли (низ ниже GROUND_BAND), опускается или поднимается низом ровно на 0:
##     у составных мешей (камень и обломок, ножки) одна часть не уходит в пол, пока другая висит;
##  3. низ каждой такой части выравнивается: вершины ниже FLAT_K × высоты (от FLAT_MIN до FLAT_MAX) — на 0;
##     скруглённое дно кувшина получает опору в 3+ точках, на глаз не меняется.

const GROUND_BAND := 0.03
const MAX_TILT := deg_to_rad(30.0)
const FLAT_K := 0.04
const FLAT_MIN := 0.004
const FLAT_MAX := 0.02


## model — цельная модель (models/prop_*.glb): поворачивается целиком, части не двигаются друг относительно друга.
static func rest(m: Mesh, model := false, settle := false) -> ArrayMesh:
	var surfs := []
	var all := PackedVector3Array()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		surfs.append(arr)
		all.append_array(arr[Mesh.ARRAY_VERTEX])
	# Части (связные по общим точкам) по всем поверхностям
	var comps := _components(surfs)
	var rot := Basis()
	if settle:
		rot = _settle(all)
	var out := ArrayMesh.new()
	var lo_all := INF
	for s in surfs.size():
		var arr: Array = surfs[s]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if rot != Basis():
			for i in v.size():
				v[i] = rot * v[i]
			if arr[Mesh.ARRAY_NORMAL] != null:
				var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				for i in n.size():
					n[i] = rot * n[i]
				arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_VERTEX] = v
		for p in v:
			lo_all = minf(lo_all, p.y)
	# Модель — целиком низом на 0 (могла быть чуть выше или ниже своего начала); у процедурного меша земля — y = 0
	# как задумано, но если ни одна часть до неё не достаёт — тоже целиком вниз
	var grounded := false
	for c: Array in comps:
		var lo := INF
		for e: Vector2i in c:
			lo = minf(lo, (surfs[e.x][Mesh.ARRAY_VERTEX] as PackedVector3Array)[e.y].y)
		grounded = grounded or lo <= GROUND_BAND
	if model or rot != Basis() or not grounded:
		pass
	else:
		lo_all = 0.0
	for arr: Array in surfs:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y -= lo_all
		arr[Mesh.ARRAY_VERTEX] = v
	# Части у земли — низом на 0, низ ровный
	for c: Array in comps:
		var lo := INF
		var hi := -INF
		for e: Vector2i in c:
			var y: float = (surfs[e.x][Mesh.ARRAY_VERTEX] as PackedVector3Array)[e.y].y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		if lo > GROUND_BAND:
			continue
		var flat := clampf((hi - lo) * FLAT_K, FLAT_MIN, FLAT_MAX)
		# Опора хотя бы в 3 разных точках: у шара или скруглённого дна нижняя вершина одна — порог до следующего кольца
		var ys := []
		var seen_xz := {}
		for e: Vector2i in c:
			var p: Vector3 = (surfs[e.x][Mesh.ARRAY_VERTEX] as PackedVector3Array)[e.y]
			var k := Vector2i(roundi(p.x * 1e3), roundi(p.z * 1e3))
			if not seen_xz.has(k) or p.y < seen_xz[k]:
				seen_xz[k] = p.y
		ys = seen_xz.values()
		ys.sort()
		if ys.size() >= 3:
			flat = clampf(maxf(flat, float(ys[2]) - lo + 1e-4), FLAT_MIN, FLAT_MAX)
		if model:
			lo = 0.0   # части модели не сдвигаются: только низ выравнивается
		for e: Vector2i in c:
			var v: PackedVector3Array = surfs[e.x][Mesh.ARRAY_VERTEX]
			var y := v[e.y].y - lo
			v[e.y].y = 0.0 if y < flat else y
			surfs[e.x][Mesh.ARRAY_VERTEX] = v
	for s in surfs.size():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfs[s])
		out.surface_set_material(s, m.surface_get_material(s))
	return out


## Связные части: массив частей, часть — [Vector2i(поверхность, вершина), …]. Вершины сливаются по положению.
static func _components(surfs: Array) -> Array:
	var parent := PackedInt32Array()
	var keys := {}
	var ids := []   # глобальный номер -> Vector2i
	var base := []
	for s in surfs.size():
		base.append(ids.size())
		var v: PackedVector3Array = surfs[s][Mesh.ARRAY_VERTEX]
		for i in v.size():
			ids.append(Vector2i(s, i))
			parent.append(ids.size() - 1)
	var find := func(x: int) -> int:
		var r := x
		while parent[r] != r:
			r = parent[r]
		var y := x
		while parent[y] != r:
			var nx := parent[y]
			parent[y] = r
			y = nx
		return r
	var unite := func(a: int, b: int) -> void:
		var ra: int = find.call(a)
		var rb: int = find.call(b)
		if ra != rb:
			parent[ra] = rb
	for s in surfs.size():
		var v: PackedVector3Array = surfs[s][Mesh.ARRAY_VERTEX]
		for i in v.size():
			var k := Vector3i(roundi(v[i].x * 1e4), roundi(v[i].y * 1e4), roundi(v[i].z * 1e4))
			var g: int = base[s] + i
			if keys.has(k):
				unite.call(g, keys[k])
			else:
				keys[k] = g
		var idx: PackedInt32Array = surfs[s][Mesh.ARRAY_INDEX] if surfs[s][Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for t in range(0, v.size() - 2, 3):
				unite.call(base[s] + t, base[s] + t + 1)
				unite.call(base[s] + t, base[s] + t + 2)
		else:
			for t in range(0, idx.size() - 2, 3):
				unite.call(base[s] + idx[t], base[s] + idx[t + 1])
				unite.call(base[s] + idx[t], base[s] + idx[t + 2])
	var groups := {}
	for g in ids.size():
		var r: int = find.call(g)
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(ids[g])
	return groups.values()


## Поворот (наклоны вокруг X и Z до MAX_TILT), при котором центр масс ниже всего над нижней точкой — устойчивое
## положение рядом с авторским. Покоординатный спуск с убывающим шагом.
static func _settle(v: PackedVector3Array) -> Basis:
	var pts := PackedVector3Array()
	var seen := {}
	var c := Vector3.ZERO
	for p in v:
		var k := Vector3i(roundi(p.x * 1e3), roundi(p.y * 1e3), roundi(p.z * 1e3))
		if not seen.has(k):
			seen[k] = true
			pts.append(p)
			c += p
	if pts.size() < 4:
		return Basis()
	c /= pts.size()
	var f := func(ax: float, az: float) -> float:
		var b := Basis(Vector3.RIGHT, ax) * Basis(Vector3.BACK, az)
		var lo := INF
		for p in pts:
			lo = minf(lo, (b * p).y)
		return (b * c).y - lo
	var ax := 0.0
	var az := 0.0
	var best: float = f.call(ax, az)
	var step := deg_to_rad(4.0)
	while step > deg_to_rad(0.02):
		var moved := false
		for d: Vector2 in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var nx := clampf(ax + d.x, -MAX_TILT, MAX_TILT)
			var nz := clampf(az + d.y, -MAX_TILT, MAX_TILT)
			var val: float = f.call(nx, nz)
			if val < best - 1e-6:
				best = val
				ax = nx
				az = nz
				moved = true
		if not moved:
			step *= 0.5
	return Basis(Vector3.RIGHT, ax) * Basis(Vector3.BACK, az)


## Прислонённое к стене (lean: копьё, щит): стена — плоскость z = 0 сзади (+Z), пол — y = 0. Меш сдвигается так, что
## касается стены самой дальней точкой и пола — самой нижней; низ выравнивается, как у стоящих.
static func lean(m: Mesh) -> ArrayMesh:
	var surfs := []
	var lo := INF
	var back := -INF
	var hi := -INF
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		surfs.append(arr)
		for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
			back = maxf(back, p.z)
	var flat := clampf((hi - lo) * FLAT_K, FLAT_MIN, FLAT_MAX * 0.5)
	var out := ArrayMesh.new()
	for s in surfs.size():
		var arr: Array = surfs[s]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var p := v[i] - Vector3(0.0, lo, back + 0.003)
			if p.y < flat:
				p.y = 0.0
			v[i] = p
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, m.surface_get_material(s))
	return out
