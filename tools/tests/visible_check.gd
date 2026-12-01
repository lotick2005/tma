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
		_add_item(k + " (узел)", k, n.global_transform, n.mesh, false)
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
	var inf: Dictionary = P.PROPS.get(kind, {})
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
	items.append({"label": label, "kind": kind, "xf": xf, "verts": verts, "faces": _faces(mesh, xf),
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
	var verts: PackedVector3Array = it.verts
	var out := PackedStringArray()
	# Глубже всего ушедшая вершина (в геометрию / в предмет)
	var worst := 0.0
	var worst_what := ""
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
				wall_ok = not _space.intersect_ray(_ray(v - wall_dir * 0.012, v + wall_dir * 0.015, GEO_LAYER, it.rid, false)).is_empty()
		if not floor_ok:
			out.append("прислонённое: не касается пола")
		if not wall_ok:
			out.append("прислонённое: не касается стены")
		return "; ".join(out)
	# Опора (у того, что стоит или лежит; на стене — нет; содержимое корзины — нет)
	if not it.flat and it.on not in ["wall"] and not P.PROPS.get(kind, {}).get("contents", false):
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
			var hit := _space.intersect_ray(_ray(v + Vector3.UP * 0.012, v + Vector3.DOWN * 0.6, GEO_LAYER | PROP_LAYER, it.rid, false))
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
		if contacts.size() < MIN_CONTACTS or spread < SPREAD:
			if min_gap == INF:
				out.append("висит: под ним нет опоры")
			elif min_gap > TOL:
				out.append("висит на %.1f см" % (min_gap * 100.0))
			else:
				out.append("криво: касается в %d точк. (разнос %.1f см)" % [contacts.size(), spread * 100.0])
	return "; ".join(out)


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
