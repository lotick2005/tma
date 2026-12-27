extends RefCounted
## Полировка демо 7, п. 2 — проверка «стоит как надо» по ВИДИМОЙ модели (не по коллизии и не по габариту реестра).
## Геометрия уровня — треугольники всех видимых мешей, слитых строителем (журнал SceneLog), предметы и тела —
## их настоящие вершины в мировых координатах. Всё это кладётся в физику как треугольники (только для лучей), и:
##  • опора: самые нижние вершины (полоса 1 см) должны касаться пола или того, на чём стоят (зазор −1…+1 см),
##    не меньше чем в MIN_CONTACTS точках, разнесённых хотя бы на SPREAD м (иначе — «висит / криво»);
##  • ни одна вершина не уходит в стену, пол или другой предмет глубже TOL (иначе — «утоплен / в стене»).
## Точка «внутри»: лучи в 6 сторон все упираются в обратную сторону треугольников (замкнутый объём).
## Используется в tools/tests/place_check.gd и tools/tests/qa_sweep.gd.

const TOL := 0.01
const MIN_CONTACTS := 3
const SPREAD := 0.04
const PHYS_SPREAD := 0.02
const GEO_LAYER := 1 << 18
const PROP_LAYER := 1 << 19
const BODY_LAYER := 1 << 20
const P := preload("res://data/props.gd")
## Виды, которые нарочно утоплены в стену или пол (вырезаны в камне, нарисованы на нём).
const INSET := ["lamp_niche", "lamp_niche_lit", "crack", "graffiti_greek", "scorch_silhouette", "blood_splatter",
	"blood_hands", "hand_hanging", "window_grille", "shutter", "herbs", "awning_ochre", "awning_blue", "awning_red",
	"balcony", "curtain", "laundry", "rope_cut", "stall_cloth_red", "stall_cloth_ochre", "stall_cloth_white"]

var holder: Node3D
## {label, kind, xf, verts (мир), rid, on, flat, body}
var items: Array = []
var _space: PhysicsDirectSpaceState3D
var _rid_label := {}
## Треугольники по телу (rid): настоящая нормаль треугольника — физика у обратной стороны отдаёт нормаль к лучу.
var _rid_faces := {}


## level — узел уровня (в его мире физика); entries — SceneLog.entries; nodes — отдельные узлы-предметы
## (MeshInstance3D: физические предметы, лотки вступления).
func build(level: Node3D, entries: Array, nodes: Array) -> void:
	holder = Node3D.new()
	holder.name = "VisibleCheck"
	level.add_child(holder)
	var geo := PackedVector3Array()
	for e: Array in entries:
		var mesh: Mesh = e[4]
		var xf: Transform3D = e[1]
		var kind: String = e[0]
		var label: String = e[5] if e.size() > 5 else ""
		if kind == "" and label == "":
			geo.append_array(_faces(mesh, xf))
		else:
			var ctx: Dictionary = e[6] if e.size() > 6 else {}
			_add_item(label if label != "" else kind, kind, xf, mesh, label != "", ctx.get("on", ""))
	for n: MeshInstance3D in nodes:
		var k: String = n.get_meta("kind", PropLibrary.kind_of(n.mesh))
		_add_item(k + " (узел)", k, n.global_transform, n.mesh, false, n.get_meta("on", ""))
		items[items.size() - 1].node = true
	var gb := StaticBody3D.new()
	gb.collision_layer = GEO_LAYER
	gb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(geo)
	cs.shape = sh
	gb.add_child(cs)
	holder.add_child(gb)
	_rid_label[gb.get_rid()] = "геометрия уровня"
	_rid_faces[gb.get_rid()] = geo
	for it: Dictionary in items:
		var b := StaticBody3D.new()
		b.collision_layer = PROP_LAYER
		b.collision_mask = 0
		var c := CollisionShape3D.new()
		var s2 := ConcavePolygonShape3D.new()
		s2.backface_collision = true
		s2.set_faces(it.faces)
		c.shape = s2
		b.add_child(c)
		holder.add_child(b)
		it.rid = b.get_rid()
		_rid_label[it.rid] = it.label
		_rid_faces[it.rid] = it.faces


func _add_item(label: String, kind: String, xf: Transform3D, mesh: Mesh, body: bool, on := "") -> void:
	var inf: Dictionary = PropLibrary.registry().get(kind, {})
	var verts := PackedVector3Array()
	var seen := {}
	for s in mesh.get_surface_count():
		var v: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in v:
			var w := xf * p
			var key := Vector3i(roundi(w.x * 500.0), roundi(w.y * 500.0), roundi(w.z * 500.0))
			if not seen.has(key):
				seen[key] = true
				verts.append(w)
	var rigid := {}
	if mesh.has_meta("drape_rigid"):
		for p: Vector3 in mesh.get_meta("drape_rigid"):
			var w := xf * p
			rigid[Vector3i(roundi(w.x * 500.0), roundi(w.y * 500.0), roundi(w.z * 500.0))] = true
	items.append({"label": label, "kind": kind, "xf": xf, "verts": verts, "faces": _faces(mesh, xf), "rigid": rigid,
		"on": "floor" if body else (on if on != "" else (inf.get("on", ["floor"]) as Array)[0]), "lean": inf.get("lean", false), "flat": inf.get("flat", false), "body": body})


func _faces(mesh: Mesh, xf: Transform3D) -> PackedVector3Array:
	var f := mesh.get_faces()
	for i in f.size():
		f[i] = xf * f[i]
	return f


## Добавить тело (запекание: улёгшееся тело — опора для следующих) неподвижными треугольниками на слое BODY_LAYER.
func add_body(mesh: Mesh, xf: Transform3D, label: String) -> RID:
	var b := StaticBody3D.new()
	b.collision_layer = BODY_LAYER
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	var f := _faces(mesh, xf)
	sh.set_faces(f)
	c.shape = sh
	b.add_child(c)
	holder.add_child(b)
	_rid_label[b.get_rid()] = label
	_rid_faces[b.get_rid()] = f
	return b.get_rid()


func remove_body(rid: RID) -> void:
	for c in holder.get_children():
		if c is StaticBody3D and (c as StaticBody3D).get_rid() == rid:
			holder.remove_child(c)
			c.free()
			break
	_rid_label.erase(rid)
	_rid_faces.erase(rid)


## Проверить всё. Вернёт {bad: [строки], per: {label: строка или ""}, n: число проверенных}.
func check_all(only: Callable = Callable()) -> Dictionary:
	var bad := []
	var per := {}
	var n := 0
	for it: Dictionary in items:
		if only.is_valid() and not only.call(it):
			continue
		n += 1
		var r := check(it)
		per[it.label + " @" + _p(it.xf.origin)] = r
		if r != "":
			bad.append("%s у %s: %s" % [it.label, _p(it.xf.origin), r])
	return {"bad": bad, "per": per, "n": n}


## Одно: "" — всё в порядке, иначе что не так.
func check(it: Dictionary) -> String:
	_space = holder.get_world_3d().direct_space_state
	var kind: String = it.kind
	if kind in INSET or it.on in ["over"]:
		return ""
	if PropLibrary.registry().get(kind, {}).has("drape"):
		return check_cloth(it)
	var verts: PackedVector3Array = it.verts
	var out := PackedStringArray()
	# Глубже всего ушедшая вершина (в геометрию / в предмет)
	var worst := 0.0
	var worst_what := ""
	# Окрашенные накладки на пол. Проверяем расстояние до видимого меша, не коллизии.
	if it.flat and it.on == "floor":
		for v in verts:
			var hit := _space.intersect_ray(_ray(v + Vector3.UP * 0.02, v + Vector3.DOWN * 0.005, GEO_LAYER, it.rid))
			if not hit.is_empty() and hit.normal.y > 0.65 and v.y - hit.position.y < 0.004999:
				return "плоская накладка ближе 5 мм к опоре %s → %s" % [v, hit.position]
	var mask := GEO_LAYER if it.flat else (GEO_LAYER | PROP_LAYER)
	for v in verts:
		var r := inside(v, mask, it.rid)
		if r.depth > worst:
			worst = r.depth
			worst_what = r.what
	if worst > TOL:
		out.append("уходит в «%s» на %.1f см" % [worst_what, worst * 100.0])
	# Прислонённое к стене: касается пола и стены (самой задней стороной, +Z предмета)
	if it.get("lean", false):
		var lo := INF
		var back := -INF
		var inv: Transform3D = (it.xf as Transform3D).affine_inverse()
		for v in verts:
			lo = minf(lo, v.y)
			back = maxf(back, (inv * v).z)
		var floor_ok := false
		var wall_ok := false
		var wall_dir: Vector3 = ((it.xf as Transform3D).basis * Vector3.BACK).normalized()
		for v in verts:
			if v.y <= lo + TOL and not floor_ok:
				floor_ok = not _space.intersect_ray(_ray(v + Vector3.UP * 0.012, v + Vector3.DOWN * 0.012, GEO_LAYER, it.rid, false)).is_empty()
			if (inv * v).z >= back - TOL * 0.5 and not wall_ok:
				wall_ok = not _space.intersect_ray(_ray(v - wall_dir * 0.012, v + wall_dir * 0.015, GEO_LAYER | PROP_LAYER, it.rid, false)).is_empty()
		if it.on == "prop":
			# К предмету: касается его видимого меша хоть одной вершиной (задней стороной)
			wall_ok = false
			var dmin := INF
			var what := ""
			# Касание — задней стороной (по wall_dir) или нависающей частью сверху на край предмета (вниз)
			for v in verts:
				for dd: Vector3 in [wall_dir, Vector3.DOWN]:
					var hh := _space.intersect_ray(_ray(v - dd * 0.012, v + dd * 0.6, PROP_LAYER, it.rid, true))
					if not hh.is_empty() and v.distance_to(hh.position) - 0.012 < dmin:
						dmin = v.distance_to(hh.position) - 0.012
						what = _rid_label.get(hh.rid, "?")
			wall_ok = dmin <= 0.015
			if not wall_ok:
				out.append("до «%s» %.1f см" % [what, dmin * 100.0])
		if not floor_ok:
			out.append("прислонённое: не касается пола")
		if not wall_ok:
			out.append("прислонённое: не касается %s" % ("предмета" if it.on == "prop" else "стены"))
		return "; ".join(out)
	# Плоское или высокое само не стоит (полировка демо 9, п. 4): толщина < 20 % высоты — нужна опора сбоку
	if not it.flat and not it.body and it.on not in ["wall"] and not PropLibrary.registry().get(kind, {}).get("stable", false):
		var side := _side_support(it)
		if side != "":
			out.append(side)
	# Опора (у того, что стоит или лежит; на стене — нет; содержимое корзины — нет)
	if not it.flat and it.on not in ["wall"] and not PropLibrary.registry().get(kind, {}).get("contents", false):
		# Касания — вершины, под которыми опора (пол, предмет, другое тело) не дальше TOL: у тела в груде рука может
		# свисать ниже точек, на которых оно лежит, поэтому смотрим все вершины снизу, а не только самые нижние
		var lo := INF
		for v in verts:
			lo = minf(lo, v.y)
		var contacts := []
		var min_gap := INF
		for v in verts:
			if not it.body and v.y > lo + TOL:
				continue
			# Обе стороны треугольников: у моделей Meshy верх местами вывернут (сетка видна с обеих сторон)
			var hit := _space.intersect_ray(_ray(v + Vector3.UP * 0.012, v + Vector3.DOWN * 0.6, GEO_LAYER | PROP_LAYER, it.rid, true))
			if hit.is_empty():
				continue
			var gap: float = v.y - (hit.position as Vector3).y
			min_gap = minf(min_gap, gap)
			if gap <= TOL:
				contacts.append(v)
		var spread := 0.0
		for a: Vector3 in contacts:
			for b: Vector3 in contacts:
				spread = maxf(spread, Vector2(a.x - b.x, a.z - b.z).length())
		# Предмет с физикой лежит, как его уложила физика (выпуклая оболочка меша): разнос касаний — от PHYS_SPREAD
		if contacts.size() < MIN_CONTACTS or spread < (PHYS_SPREAD if it.get("node", false) else SPREAD):
			if min_gap == INF:
				out.append("висит: под ним нет опоры")
			elif min_gap > TOL:
				out.append("висит на %.1f см" % (min_gap * 100.0))
			else:
				out.append("криво: касается в %d точк. (разнос %.1f см)" % [contacts.size(), spread * 100.0])
	return "; ".join(out)


## "" — устойчиво; иначе «стоит само без опоры сбоку». Тонкое по горизонтали в осях предмета (толщина < 20 % высоты,
## выше 15 см) должно касаться чего-то сбоку (стена, предмет) в верхней половине.
func _side_support(it: Dictionary) -> String:
	var inv: Transform3D = (it.xf as Transform3D).affine_inverse()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var verts: PackedVector3Array = it.verts
	for v in verts:
		var l := inv * v
		lo = lo.min(l)
		hi = hi.max(l)
	var sz := hi - lo
	var sc := (it.xf as Transform3D).basis.get_scale()
	var h := sz.y * sc.y
	var thin := minf(sz.x * sc.x, sz.z * sc.z)
	if h < 0.15 or thin >= 0.2 * h:
		return ""
	var b: Basis = (it.xf as Transform3D).basis.orthonormalized()
	var y_mid := lo.y + sz.y * 0.5
	for v in verts:
		if (inv * v).y < y_mid:
			continue
		for d: Vector3 in [b.x, -b.x, b.z, -b.z]:
			if not _space.intersect_ray(_ray(v - d * 0.005, v + d * 0.02, GEO_LAYER | PROP_LAYER, it.rid, false)).is_empty():
				return ""
	return "стоит само: толщина %.0f см при высоте %.0f см, опоры сбоку нет" % [thin * 100.0, h * 100.0]


## Ткань (полировка демо 9, п. 2): каждая вершина не ниже видимой поверхности под ней (пол, ступени, предметы)
## и не выше CLOTH_MAX над ней — кроме свисающих краёв (рядом, в CLOTH_EDGE м, поверхность выше на 2+ см) и жёстких
## частей (drape.rigid: ком пелен, полоса с гвоздя).
const CLOTH_MAX := 0.03
const CLOTH_BELOW := 0.004
const CLOTH_EDGE := 0.2


func check_cloth(it: Dictionary) -> String:
	var verts: PackedVector3Array = it.verts
	# Жёсткие вершины (ком пелен, полоса с гвоздя — drape.rigid) — только они не обязаны лежать в 3 см от поверхности
	var rigid: Dictionary = it.get("rigid", {})
	var surf := PackedFloat32Array()
	var below := 0
	var worst_below := 0.0
	for v in verts:
		# Сверху вниз до самой вершины: поверхность выше вершины — вершина под ней
		var top := _space.intersect_ray(_ray(v + Vector3.UP * 0.25, v + Vector3.DOWN * 0.6, GEO_LAYER | PROP_LAYER | BODY_LAYER, it.rid, false))
		var y := NAN if top.is_empty() else (top.position as Vector3).y
		surf.append(y)
		# Под поверхностью — только под полом и ступенями (на ткань может лечь предмет: это не «под ним»)
		var g := _space.intersect_ray(_ray(v + Vector3.UP * 0.25, v + Vector3.DOWN * 0.6, GEO_LAYER, it.rid, false))
		var gy := NAN if g.is_empty() else (g.position as Vector3).y
		if not is_nan(gy) and gy - v.y > CLOTH_BELOW:
			below += 1
			worst_below = maxf(worst_below, gy - v.y)
	var high := 0
	var worst_high := 0.0
	for i in verts.size():
		var v := verts[i]
		if is_nan(surf[i]):
			continue
		var gap := v.y - surf[i]
		if gap <= CLOTH_MAX or rigid.has(Vector3i(roundi(v.x * 500.0), roundi(v.y * 500.0), roundi(v.z * 500.0))):
			continue
		var edge := false
		for j in verts.size():
			if not is_nan(surf[j]) and surf[j] > surf[i] + 0.02 and Vector2(verts[j].x - v.x, verts[j].z - v.z).length() < CLOTH_EDGE:
				edge = true
				break
		if not edge:
			high += 1
			worst_high = maxf(worst_high, gap)
	var out := PackedStringArray()
	if below > 0:
		out.append("ткань: %d вершин под поверхностью (до %.1f см)" % [below, worst_below * 100.0])
	if high > 0:
		out.append("ткань: %d вершин выше %.0f см над поверхностью (до %.1f см)" % [high, CLOTH_MAX * 100.0, worst_high * 100.0])
	return "; ".join(out)


## Полировка демо 11, п. 8: огонёк (Glows: огонь светильника, ниши, жаровни, печи) не внутри видимой модели
## соседнего предмета. Свои предметы огня (flame, glow, fire в реестре) не в счёт. Внутри — если из точки по 5 и
## больше из 6 направлений первый треугольник этого предмета повёрнут от неё (открытый верх ящика — тоже внутри).
## Вернёт "" или что не так.
func check_glow(p: Vector3) -> String:
	for it: Dictionary in items:
		var inf: Dictionary = PropLibrary.registry().get(it.kind, {})
		if inf.has("flame") or inf.has("glow") or inf.has("fire") or it.body:
			continue
		if not it.has("aabb"):
			var f: PackedVector3Array = it.faces
			var ab := AABB(f[0], Vector3.ZERO) if f.size() > 0 else AABB()
			for v in f:
				ab = ab.expand(v)
			it.aabb = ab
		if not (it.aabb as AABB).grow(0.005).has_point(p):
			continue
		var n_in := 0
		for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var best := INF
			var back := false
			var f2: PackedVector3Array = it.faces
			for i in range(0, f2.size(), 3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(p, d, f2[i], f2[i + 1], f2[i + 2])
				if hit != null:
					var dist := p.distance_to(hit)
					if dist < best:
						best = dist
						back = (f2[i + 2] - f2[i]).cross(f2[i + 1] - f2[i]).dot(d) > 0.0
			if best < INF and back:
				n_in += 1
		if n_in >= 5:
			return "огонёк внутри %s (у %s)" % [it.label, _p(it.xf.origin)]
	return ""


## Насколько точка внутри замкнутого объёма (геометрия или предмет, кроме exclude): {depth, what}.
func inside(v: Vector3, mask: int, exclude: RID) -> Dictionary:
	var dirs := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	_space = holder.get_world_3d().direct_space_state
	var depth := INF
	var what := ""
	for d: Vector3 in dirs:
		var hit := _space.intersect_ray(_ray(v, v + d * 2.0, mask, exclude))
		if hit.is_empty() or face_normal(hit).dot(d) <= 0.0:
			return {"depth": 0.0, "what": ""}
		var dist := v.distance_to(hit.position)
		if dist < depth:
			depth = dist
			what = _rid_label.get(hit.rid, "?")
	return {"depth": depth, "what": what}


## Нормаль треугольника, в который попал луч (наружу — как у лицевой стороны).
func face_normal(hit: Dictionary) -> Vector3:
	var f: PackedVector3Array = _rid_faces.get(hit.rid, PackedVector3Array())
	var i: int = hit.get("face_index", -1)
	if i < 0 or i * 3 + 2 >= f.size():
		return hit.normal
	var a := f[i * 3]
	return (f[i * 3 + 2] - a).cross(f[i * 3 + 1] - a).normalized()


func _ray(a: Vector3, b: Vector3, mask: int, exclude: RID, back := true) -> PhysicsRayQueryParameters3D:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, [exclude] if exclude.is_valid() else [])
	q.hit_back_faces = back
	q.hit_from_inside = false
	return q


static func _p(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]
