class_name PlaceWorld
extends RefCounted
## Геометрия уровня для расстановщика (scripts/prop_placer.gd, scripts/corpse_placer.gd): коробки и треугольники,
## которые строитель уровня (LevelBuilder) собрал как заслонители, — без физического движка (новые коллизии физика
## видит только после шага, а уровень собирается в одном кадре). Свой луч и «точка внутри стены» по сетке 2×2 м.
## Наклонные коробки (пандусы под ступенями террас) — только для «внутри», не для опоры: опора — видимые ступени.

const CELL := 2.0

## Коробки: инверсный трансформ центра и половина размера.
var _inv: Array[Transform3D] = []
var _xf: Array[Transform3D] = []
var _half: PackedVector3Array = PackedVector3Array()
var _tilted: PackedByteArray = PackedByteArray()
## 1 — коробку добавил расстановщик (мебель): проверка «висит / утоплен» её не видит.
var _extra: PackedByteArray = PackedByteArray()
## Треугольники (по три точки подряд).
var _tri := PackedVector3Array()
## Клетка сетки → [индексы коробок, индексы треугольников].
var _grid := {}
## Дополнительные коробки (мебель, ниши), добавленные расстановщиком: тоже опора и препятствие.
var extra_count := 0


func _init(boxes: Array, faces: PackedVector3Array) -> void:
	for b: Array in boxes:
		add_box(b[0], b[1], false)
	extra_count = 0
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]
		var bb := faces[i + 1]
		var c := faces[i + 2]
		var ti := _tri.size() / 3
		_tri.append(a)
		_tri.append(bb)
		_tri.append(c)
		var lo := a.min(bb).min(c)
		var hi := a.max(bb).max(c)
		for key in _cells(lo, hi):
			_slot(key)[1].append(ti)


## Коробка: xf — центр, size — размер.
func add_box(xf: Transform3D, size: Vector3, extra := true) -> int:
	var bi := _xf.size()
	_extra.append(1 if extra else 0)
	_xf.append(xf)
	_inv.append(xf.affine_inverse())
	_half.append(size * 0.5)
	_tilted.append(1 if absf(xf.basis.y.normalized().y) < 0.999 else 0)
	var corners := _box_aabb(xf, size)
	for key in _cells(corners.position, corners.end):
		_slot(key)[0].append(bi)
	extra_count += 1
	return bi


func _box_aabb(xf: Transform3D, size: Vector3) -> AABB:
	var h := size * 0.5
	var ab := AABB(xf * -h, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				ab = ab.expand(xf * Vector3(h.x * sx, h.y * sy, h.z * sz))
	return ab


func _slot(key: Vector2i) -> Array:
	if not _grid.has(key):
		_grid[key] = [PackedInt32Array(), PackedInt32Array()]
	return _grid[key]


func _cells(lo: Vector3, hi: Vector3) -> Array:
	var out := []
	var x0 := floori(lo.x / CELL)
	var x1 := floori(hi.x / CELL)
	var z0 := floori(lo.z / CELL)
	var z1 := floori(hi.z / CELL)
	if (x1 - x0 + 1) * (z1 - z0 + 1) > 40000:
		push_warning("PlaceWorld: слишком большая коробка, пропущена")
		return out
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			out.append(Vector2i(x, z))
	return out


func _candidates(lo: Vector3, hi: Vector3) -> Array:
	var boxes := {}
	var tris := {}
	for key in _cells(lo, hi):
		var s: Variant = _grid.get(key)
		if s == null:
			continue
		for i in (s[0] as PackedInt32Array):
			boxes[i] = true
		for i in (s[1] as PackedInt32Array):
			tris[i] = true
	return [boxes.keys(), tris.keys()]


## Луч from → to: {} — ничего; иначе {pos, normal, t (0…1)}. support = true — без наклонных коробок (пандусов).
func ray(from: Vector3, to: Vector3, support := false, no_extra := false, skip := -1) -> Dictionary:
	var c := _candidates(from.min(to), from.max(to))
	var best_t := INF
	var best_n := Vector3.ZERO
	var d := to - from
	for i: int in c[0]:
		if support and _tilted[i] == 1:
			continue
		if (no_extra and _extra[i] == 1) or i == skip:
			continue
		var inv := _inv[i]
		var o := inv * from
		var dl := inv.basis * d
		var h := _half[i]
		var t0 := 0.0
		var t1 := 1.0
		var n_axis := -1
		var n_sign := 0.0
		var miss := false
		for a in 3:
			if absf(dl[a]) < 1e-9:
				if o[a] < -h[a] or o[a] > h[a]:
					miss = true
					break
				continue
			var ta := (-h[a] - o[a]) / dl[a]
			var tb := (h[a] - o[a]) / dl[a]
			var sgn := -1.0
			if ta > tb:
				var tmp := ta
				ta = tb
				tb = tmp
				sgn = 1.0
			if ta > t0:
				t0 = ta
				n_axis = a
				n_sign = sgn
			t1 = minf(t1, tb)
			if t0 > t1:
				miss = true
				break
		if miss or n_axis < 0:
			continue
		if t0 < best_t:
			best_t = t0
			var nl := Vector3.ZERO
			nl[n_axis] = n_sign
			best_n = (_xf[i].basis * nl).normalized()
	for ti: int in c[1]:
		var a := _tri[ti * 3]
		var b := _tri[ti * 3 + 1]
		var cc := _tri[ti * 3 + 2]
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, a, b, cc)
		if hit == null:
			continue
		var t := from.distance_to(hit) / maxf(d.length(), 1e-6)
		if t < best_t:
			best_t = t
			var n := (b - a).cross(cc - a).normalized()
			best_n = n if n.dot(d) < 0.0 else -n
	if best_t == INF:
		return {}
	return {"pos": from + d * best_t, "normal": best_n, "t": best_t}


## Земля (горизонтальная опора) под точкой: луч сверху вниз от p.y + up до p.y − down. NAN — нет опоры.
func floor_at(p: Vector3, up := 1.2, down := 3.0, no_extra := false, skip := -1) -> float:
	var from := p + Vector3.UP * up
	var to := p + Vector3.DOWN * down
	for _i in 4:
		var hit := ray(from, to, true, no_extra, skip)
		if hit.is_empty():
			return NAN
		if (hit.normal as Vector3).y > 0.7:
			return (hit.pos as Vector3).y
		# Попали в бок (край стены) — продолжить чуть ниже
		from = (hit.pos as Vector3) + Vector3.DOWN * 0.02
	return NAN


## Точка внутри стены / предмета (с запасом margin внутрь).
func inside(p: Vector3, margin := 0.0, no_extra := false) -> bool:
	var c := _candidates(p, p)
	for i: int in c[0]:
		if no_extra and _extra[i] == 1:
			continue
		var o := _inv[i] * p
		var h := _half[i] - Vector3.ONE * margin
		if absf(o.x) < h.x and absf(o.y) < h.y and absf(o.z) < h.z:
			return true
	return false
