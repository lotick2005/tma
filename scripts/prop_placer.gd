class_name PropPlacer
extends RefCounted
## Расстановщик предметов (полировка демо 6, CLAUDE.md §0 «Ассеты»): всё, что стоит на уровне, ставится через него.
## В данных уровня — только вид (реестр data/props.gd) и примерное место; дальше расстановщик сам:
##  • опускает предмет лучом на поверхность и ставит низом на неё (зазор GAP); на ступенях — на ближайшую ровную
##    площадку (все углы опоры на одной высоте);
##  • предмет «на стену» (on: wall) — находит ближайшую стену лучом, прижимает задней стороной и поворачивает по нормали;
##  • на стол / полку / нишу — на верх ближайшей мебели с "surface" (её регистрирует сам, когда ставит);
##  • не даёт предметам пересекаться друг с другом и со стенами: сдвигает до SHIFT_MAX, иначе пропускает (в отчёт);
##  • не ставит ничего в дверных проёмах, на полосе посередине главной дороги шириной ROAD_HALF × 2 и ближе
##    ROUTE_CLEAR к точкам маршрутов святых;
##  • случайность (поворот, масштаб, сдвиг) — от seed уровня: расстановка одинаковая при каждом запуске.
## Геометрию берёт у строителя уровня (PlaceWorld из заслонителей LevelBuilder) — без физического движка.
## Отчёт (сколько поставлено, сдвинуто, пропущено и почему, висящие и утопленные) — report(), в отладке печатается.

const P := preload("res://data/props.gd")
## Зазор между низом предмета и опорой, м.
const GAP := 0.004
## Плоское на полу (кровь, пыль, следы, пелены) — выше видимого пола на столько, м (полировка демо 8: 0,5–1 см;
## вместе со сдвигом глубины в шейдере не мерцает при движении камеры).
const FLAT_GAP := 0.008
## Насколько можно сдвинуть предмет, чтобы он встал, м, и шаг поиска.
const SHIFT_MAX := 0.5
const SHIFT_STEP := 0.1
## Половина свободной полосы посередине главной дороги, м.
const ROAD_HALF := 0.6
## С полосы дороги предмет сдвигается к её краю не дальше этого, м (дальше — пропуск).
const ROAD_PUSH := 1.2
## Свободно вокруг точек маршрутов святых, м.
const ROUTE_CLEAR := 0.6
## Разброс высот опоры под одним предметом, при котором он ещё «на ровном», м.
const STEP_TOL := 0.02
## Висит / утоплен, если опора под углом дальше этого, м (проверка после расстановки).
const CHECK_TOL := 0.03

var world: PlaceWorld
var quarter: QuarterBuilder
var builder: LevelBuilder
var glows: Glows
var rng := RandomNumberGenerator.new()
## true — ничего не ставить (случайные числа вызывающий всё равно тянет).
var suppress := false
## Предметы с физикой: [вид, точка низа, поворот] — уровень создаёт их, когда начнётся стелс.
var phys_spawns: Array = []
## Точки маршрутов святых (мир).
var route_points: Array = []
## Поставленные: [вид, Transform3D, AABB (локально, с масштабом), твёрдый (занимает место), где опора (on), тег].
var placed: Array = []
var stats := {"placed": 0, "shifted": 0, "skipped": [], "moved_notes": []}
## Огонь поставленных жаровен (реестр: fire): {light, energy, range, sound, at, kind} — свет и звук создаёт уровень.
var fires: Array = []
## Тела (corpse_placer): [Transform3D, AABB меша] — предмет с опцией avoid_bodies (история тела) на них не ложится.
var bodies: Array = []
## Узел последнего предмета, поставленного с опцией node (place_node).
var last_node: MeshInstance3D

var _surfaces: Array = []
## Сетка 2 м → индексы поставленных (чтобы проверять пересечения только с соседями).
var _grid := {}
## Коробка коллизии, которую добавил последний emit (−1 — нет): проверка «висит» её не видит у самого предмета.
var _last_box := -1
var _road := {}
var _mat: Material


func _init(place_world: PlaceWorld, quarter_builder: QuarterBuilder, level_builder: LevelBuilder, level_glows: Glows,
		seed_value: int) -> void:
	world = place_world
	quarter = quarter_builder
	builder = level_builder
	glows = level_glows
	rng.seed = seed_value
	_mat = PropLibrary.material()
	if quarter:
		_build_road()


## Ставить дальше в другой строитель и огоньки (предметы «после тьмы» — отдельным узлом).
func set_builder(level_builder: LevelBuilder, level_glows: Glows) -> void:
	builder = level_builder
	glows = level_glows


# ─── Главное: поставить предмет ──────────────────────────────────────────────

## Поставить вид kind около approx (мир; y — примерная высота: земля клетки). yaw — поворот (рад; NAN — по правилу rot).
## opts: on — куда (floor, wall, table, shelf, niche, roof, over), side — направление к стене (Vector3),
## scale — масштаб, indoor — слой «внутри» (по умолчанию по клетке), phys — предмет с физикой,
## below — искать опору ниже approx (подвал под комнатой), tag — подпись в отчёте, no_shift — не сдвигать,
## node — поставить отдельным узлом MeshInstance3D в этот узел (не в пакет), solo — не проверять соседей.
## Вернёт Transform3D или null (не встал — в отчёте).
func place(kind: String, approx: Vector3, yaw: float = NAN, opts: Dictionary = {}) -> Variant:
	if suppress:
		return null
	if not PropLibrary.has(kind):
		_skip(kind, approx, "нет в реестре data/props.gd")
		return null
	var inf := PropLibrary.info(kind)
	var on: String = opts.get("on", (inf.get("on", ["floor"]) as Array)[0])
	var phys: bool = opts.get("phys", false)
	var scl: float = opts.get("scale", 1.0)
	var spread: float = inf.get("scale", 0.0)
	var rnd := rng.randf_range(-1.0, 1.0)
	if spread > 0.0 and not phys:
		scl *= 1.0 + spread * rnd
	var rot: String = inf.get("rot", "any")
	var auto_yaw := rng.randf() * TAU
	if is_nan(yaw):
		yaw = auto_yaw if rot in ["any", "side"] else 0.0
	var ab := _local_aabb(kind, scl)
	var res: Variant = null
	match on:
		"wall":
			res = _on_wall(kind, approx, yaw, ab, opts)
		"table", "shelf", "niche":
			res = _on_surface(kind, approx, yaw, ab, on, opts)
			if res == null:
				stats.moved_notes.append("%s у %s: нет мебели «%s» — на пол" % [kind, _where(approx), on])
				res = _on_floor(kind, approx, yaw, ab, opts)
		"roof":
			var top := world.floor_at(approx, 14.0, 4.0)
			if is_nan(top):
				_skip(kind, approx, "нет крыши")
			else:
				res = Transform3D(Basis(Vector3.UP, yaw), Vector3(approx.x, top - ab.position.y + GAP, approx.z))
		"over":
			# Поверх другого предмета на той же точке (или в воздухе на lift над землёй): высоту задаёт меш
			var g := world.floor_at(approx, 0.6)
			res = Transform3D(Basis(Vector3.UP, yaw), Vector3(approx.x, (approx.y if is_nan(g) else g) + float(opts.get("lift", 0.0)), approx.z))
		_:
			res = _on_floor(kind, approx, yaw, ab, opts)
	if res == null:
		return null
	var xf: Transform3D = res
	xf.basis = xf.basis.scaled(Vector3.ONE * scl) if not is_equal_approx(scl, 1.0) else xf.basis
	var solid := _is_solid(kind) and on in ["floor", "roof"]
	placed.append([kind, xf, ab, solid, on, opts.get("tag", "")])
	var gkey := Vector2i(floori(xf.origin.x / 2.0), floori(xf.origin.z / 2.0))
	if not _grid.has(gkey):
		_grid[gkey] = []
	(_grid[gkey] as Array).append(placed.size() - 1)
	stats.placed += 1
	if inf.has("surface"):
		var top_y: float = xf.origin.y + float(inf.get("top", ab.end.y))
		_surfaces.append({"type": inf.surface, "xf": xf, "ab": ab, "top": top_y, "id": placed.size() - 1})
	if phys:
		phys_spawns.append([kind, xf.origin, yaw])
	elif opts.has("node"):
		# Отдельным узлом (не в общий пакет): то, что двигается или появляется после сборки уровня — лотки
		# вступления (их опрокидывают), камень, который роняет святой, камень под светильником
		var mi := MeshInstance3D.new()
		mi.name = "Prop_" + kind
		mi.mesh = PropLibrary.mesh(kind)
		mi.material_override = PropLibrary.material_for(kind)
		mi.set_meta("placed_by", "prop_placer")
		mi.set_meta("kind", kind)
		(opts.node as Node).add_child(mi)
		mi.global_transform = xf
		if opts.get("indoor", _indoor_at(xf.origin)):
			mi.layers = 1 << (LevelBuilder.INTERIOR_LAYER - 1)
		PropRegistry.add(kind, xf)
		last_node = mi
	else:
		var indoor: bool = opts.get("indoor", _indoor_at(xf.origin))
		_last_box = -1
		if SceneLog.enabled:
			SceneLog.context = {"on": on}
		emit(kind, xf, indoor)
		SceneLog.context = {}
		(placed[placed.size() - 1] as Array).append(_last_box)
	return xf


## Предмет отдельным узлом MeshInstance3D в parent (см. опцию node в place): вернёт узел или null (не встал).
func place_node(kind: String, approx: Vector3, yaw: float, parent: Node, opts: Dictionary = {}) -> MeshInstance3D:
	var o := opts.duplicate()
	o.node = parent
	last_node = null
	if place(kind, approx, yaw, o) == null:
		return null
	return last_node


## Набор (data/props.gd SETS): предметы относительно точки и поворота.
func place_set(set_name: String, approx: Vector3, yaw: float, opts: Dictionary = {}) -> void:
	var items: Array = P.SETS.get(set_name, [])
	if items.is_empty():
		_skip("set:" + set_name, approx, "нет набора в data/props.gd SETS")
		return
	var basis := Basis(Vector3.UP, yaw)
	for it: Array in items:
		var o := opts.duplicate()
		if it.size() > 4:
			o.merge(it[4], true)
		var off := basis * Vector3(it[1], 0.0, it[2])
		var y: float = NAN if (it[3] == null) else yaw + deg_to_rad(float(it[3]))
		place(it[0], approx + off, y, o)


# ─── Куда ставить ────────────────────────────────────────────────────────────

func _on_floor(kind: String, approx: Vector3, yaw: float, ab: AABB, opts: Dictionary) -> Variant:
	var flat: bool = PropLibrary.info(kind).get("flat", false)
	var up := -0.35 if opts.get("below", false) else 1.2
	var offsets := [Vector2.ZERO]
	if not opts.get("no_shift", false):
		var r := SHIFT_STEP
		while r <= SHIFT_MAX + 0.001:
			for i in 8:
				var a := TAU * i / 8.0 + rng.randf() * 0.1
				offsets.append(Vector2(cos(a), sin(a)) * r)
			r += SHIFT_STEP
	var why := ""
	for o: Vector2 in offsets:
		var p := approx + Vector3(o.x, 0.0, o.y)
		# На пол — всегда на землю, не на коробку коллизии мебели (её видимый верх другой: предмет висел бы над
		# прилавком); на мебель — только с on: table (верх по видимому мешу)
		var y := _support(p, yaw, ab, up, true)
		if is_nan(y):
			why = "нет ровной опоры (ступень, край)"
			continue
		var origin := Vector3(p.x, y - ab.position.y + (FLAT_GAP if flat else GAP), p.z)
		var bad := _blocked(kind, origin, yaw, ab, opts, flat)
		if bad != "":
			why = bad
			continue
		if o != Vector2.ZERO:
			stats.shifted += 1
		return Transform3D(Basis(Vector3.UP, yaw), origin)
	# Стоит на полосе посередине главной дороги — к ближнему краю полосы (поперёк дороги, до ROAD_PUSH)
	if why == "полоса посередине главной дороги" and quarter and not opts.get("no_road_push", false):
		var key := Vector2i(floori(approx.x - quarter.x0), floori(approx.z - quarter.z0))
		for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _road.has(key + d):
				key += d
				break
		if _road.has(key):
			var e: Array = _road[key]
			var axis: int = e[0]
			var off: float = approx[axis] - float(e[1])
			# Поворот как был, потом — вдоль дороги (длинный предмет поперёк полосы не уместится у края)
			for y2: float in [yaw, yaw + PI * 0.5, yaw - PI * 0.5]:
				var ext := _extent(ab, y2, axis)
				var push: float = (ROAD_HALF + 0.05 - ext.x - off) if off >= 0.0 else (-ROAD_HALF - 0.05 - ext.y - off)
				if absf(push) > ROAD_PUSH:
					continue
				var p2 := approx
				p2[axis] += push
				var o2 := opts.duplicate()
				o2.no_shift = true
				o2.no_road_push = true
				var res: Variant = _on_floor(kind, p2, y2, ab, o2)
				(stats.skipped as Array).resize((stats.skipped as Array).size() - (0 if res != null else 1))
				if res != null:
					stats.shifted += 1
					stats.moved_notes.append("%s у %s: с полосы дороги на %.2f м" % [kind, _where(approx), absf(push)])
					return res
	# Должен стоять именно здесь (то, что опрокинули в катсцене): на опору, как есть — в отчёт
	if opts.get("force", false):
		var y := _support(approx, yaw, ab, up, true)
		if is_nan(y):
			y = world.floor_at(approx, up, 3.5)
		if not is_nan(y):
			stats.moved_notes.append("%s у %s: поставлен как в катсцене (%s)" % [kind, _where(approx), why])
			return Transform3D(Basis(Vector3.UP, yaw), Vector3(approx.x, y - ab.position.y + (FLAT_GAP if flat else GAP), approx.z))
	_skip(kind, approx, why)
	return null


## Размер предмета вдоль оси мира (0 — x, 2 — z) при повороте yaw: (от, до) относительно его точки.
static func _extent(ab: AABB, yaw: float, axis: int) -> Vector2:
	var lo := INF
	var hi := -INF
	for c in _corners(Vector3.ZERO, yaw, ab):
		var v: float = (c as Vector2).x if axis == 0 else (c as Vector2).y
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return Vector2(lo, hi)


## Высота ровной опоры под предметом (центр и углы низа) или NAN.
func _support(p: Vector3, yaw: float, ab: AABB, up: float, ground_only := false) -> float:
	var basis := Basis(Vector3.UP, yaw)
	var lo := INF
	var hi := -INF
	var pts := [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]
	for f: Vector2 in pts:
		var l := Vector3(ab.position.x + ab.size.x * f.x, 0.0, ab.position.z + ab.size.z * f.y)
		var w := p + basis * l
		# Угол над стеной (краем уходит в неё) — опору не считаем: «упирается в стену» решит проверка ниже
		if f != Vector2(0.5, 0.5) and world.inside(Vector3(w.x, p.y + 0.5, w.z), 0.0, true):
			continue
		var y := world.floor_at(Vector3(w.x, p.y, w.z), up, 3.5, ground_only)
		if is_nan(y):
			return NAN
		lo = minf(lo, y)
		hi = maxf(hi, y)
	if hi - lo > STEP_TOL:
		return NAN
	return hi


## Почему здесь нельзя ("" — можно).
func _blocked(kind: String, origin: Vector3, yaw: float, ab: AABB, opts: Dictionary, flat: bool) -> String:
	if flat:
		return ""
	var low: bool = PropLibrary.info(kind).get("low", false)
	var basis := Basis(Vector3.UP, yaw)
	var heights := [0.06] if low else [0.06, clampf(ab.size.y * 0.6, 0.06, 1.2)]
	var pts := []
	for fx in [0.04, 0.5, 0.96]:
		for fz in [0.04, 0.5, 0.96]:
			pts.append(origin + basis * Vector3(ab.position.x + ab.size.x * fx, 0.0, ab.position.z + ab.size.z * fz))
	# Сначала дешёвое: двери, полоса дороги, маршруты святых; потом соседи; стены — последними
	if quarter:
		for w: Vector3 in pts:
			if not opts.get("door_ok", false) and _is_door(w):
				return "дверной проём"
			if not opts.get("road_ok", false) and _on_road_line(w):
				return "полоса посередине главной дороги"
	var radius := Vector2(ab.size.x, ab.size.z).length() * 0.5
	if opts.get("avoid_bodies", false):
		for b: Array in bodies:
			var bxf: Transform3D = b[0]
			var bab: AABB = b[1]
			if absf(bxf.origin.y - origin.y) < 1.0 and _obb_overlap(origin, yaw, ab, bxf.origin, bxf.basis.get_euler().y, bab):
				return "на теле"
	for rp: Vector3 in route_points:
		if Vector2(rp.x - origin.x, rp.z - origin.z).length() < ROUTE_CLEAR + radius * 0.6:
			return "на маршруте святого"
	# Низкое (черепки, камни) тоже не ложится в мебель и крупное; друг с другом низкие не проверяются
	var y0 := origin.y + ab.position.y
	var y1 := origin.y + ab.end.y
	var me_solid := _is_solid(kind)
	for i: int in ([] if opts.get("solo", false) else _near_placed(origin)):
		var e: Array = placed[i]
		if i == opts.get("support_id", -1) or e[4] not in ["floor", "roof"]:
			continue
		# Крупное не встаёт на низкое и крупное; низкое не ложится под крупное; низкие друг с другом — только если
		# одно из них совсем тонкое (до 1,2 см: монеты, черепки) — иначе видно, как одно входит в другое
		if not e[3] and not me_solid and minf((e[2] as AABB).size.y, ab.size.y) < 0.012:
			continue
		if PropLibrary.info(e[0]).get("flat", false) or PropLibrary.info(e[0]).get("shell", false):
			continue
		# Совсем тонкое низкое (монеты, черепки) крупному не мешает — оно на нём не «стоит»
		if not e[3] and (e[2] as AABB).size.y < 0.04:
			continue
		var oxf: Transform3D = e[1]
		var oab: AABB = e[2]
		if oxf.origin.y + oab.end.y < y0 + 0.01 or oxf.origin.y + oab.position.y > y1 - 0.01:
			continue
		if _obb_overlap(origin, yaw, ab, oxf.origin, oxf.basis.orthonormalized().get_euler().y, oab):
			return "пересекается с «%s»" % e[0]
	for w: Vector3 in pts:
		for h: float in heights:
			if world.inside(Vector3(w.x, y0 + h, w.z), 0.01):
				return "упирается в стену"
	return ""


## Поставленные рядом (сетка 2 м): индексы в placed.
func _near_placed(p: Vector3) -> Array:
	var out := []
	var cx := floori(p.x / 2.0)
	var cz := floori(p.z / 2.0)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var key := Vector2i(cx + dx, cz + dz)
			if _grid.has(key):
				out.append_array(_grid[key])
	return out


func _on_wall(kind: String, approx: Vector3, _yaw: float, ab: AABB, opts: Dictionary) -> Variant:
	var g := world.floor_at(approx)
	if is_nan(g):
		g = approx.y
	var dirs := []
	if opts.has("side"):
		dirs.append(opts.side)
	else:
		dirs = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	var best: Dictionary = {}
	var best_d := INF
	# Лучи на нескольких высотах: над дверью (навес) на высоте пояса стены нет
	for h: float in [1.0, 2.5, 0.3, 3.4]:
		for d: Vector3 in dirs:
			var from := Vector3(approx.x, g + h, approx.z) - d * 0.3
			var hit := world.ray(from, from + d * 1.9, true, true)
			if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
				continue
			var dist := from.distance_to(hit.pos)
			if dist < best_d - 0.01:
				best_d = dist
				best = hit
		if not best.is_empty():
			break
	if best.is_empty():
		_skip(kind, approx, "нет стены рядом")
		return null
	var n: Vector3 = best.normal
	n.y = 0.0
	n = n.normalized()
	var yaw := atan2(-n.x, -n.z)
	var at: Vector3 = best.pos
	# Сдвиг вдоль стены — как в примерной точке
	var along := Vector3(-n.z, 0.0, n.x)
	var p := at + along * along.dot(approx - at)
	var pg := world.floor_at(p + n * 0.15)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, g if is_nan(pg) else pg, p.z))


func _on_surface(kind: String, approx: Vector3, yaw: float, ab: AABB, on: String, opts: Dictionary) -> Variant:
	var want := "table" if on == "table" else on
	var best: Dictionary = {}
	var best_d := 1.4
	for s: Dictionary in _surfaces:
		if s.type != want:
			continue
		var sxf: Transform3D = s.xf
		var d := Vector2(sxf.origin.x - approx.x, sxf.origin.z - approx.z).length()
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return null
	var sxf: Transform3D = best.xf
	var sab: AABB = best.ab
	var inv := sxf.affine_inverse()
	var l := inv * approx
	var r := maxf(ab.size.x, ab.size.z) * 0.5 + 0.03
	l.x = clampf(l.x, sab.position.x + r, sab.end.x - r) if sab.size.x > r * 2.0 else sab.get_center().x
	l.z = clampf(l.z, sab.position.z + r, sab.end.z - r) if sab.size.z > r * 2.0 else sab.get_center().z
	var w := sxf * Vector3(l.x, 0.0, l.z)
	# Верх — по видимому мешу мебели под предметом (центр и углы низа), а не по числу из реестра: иначе предмет
	# висит над столом или уходит в него
	var top: float = best.top
	var skind: String = placed[best.id][0]
	var sscale := sxf.basis.get_scale().y
	var hint: float = (best.top - sxf.origin.y) / sscale
	var found := -INF
	var basis := Basis(Vector3.UP, yaw)
	for f: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]:
		var pw := w + basis * Vector3(ab.position.x + ab.size.x * f.x, 0.0, ab.position.z + ab.size.z * f.y)
		var pl := inv * pw
		var t := PropLibrary.top_at(skind, pl.x, pl.z, hint)
		if not is_nan(t):
			found = maxf(found, sxf.origin.y + t * sscale)
	if found > -INF:
		# У модели стола верх не идеально ровный: предмет садится на 5 мм ниже самой высокой точки под ним — касается
		# в нескольких точках, а не на одном бугорке (в стол глубже 1 см не входит)
		top = found - 0.005
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(w.x, top - ab.position.y + GAP, w.z))


# ─── Как предмет попадает в уровень ──────────────────────────────────────────

## Меш в пакет строителя (MultiMesh для частых), коробка коллизии, огоньки, дым и то, что ставится вместе (also).
func emit(kind: String, xf: Transform3D, indoor: bool) -> void:
	var inf := PropLibrary.info(kind)
	PropRegistry.add(kind, xf)
	builder.layer = LevelBuilder.INTERIOR_LAYER if indoor else 1
	var mat: Material = PropLibrary.material_for(kind) if inf.has("mat") or inf.has("model") or inf.get("flat", false) else _mat
	if inf.get("mm", false):
		builder.add_instance(PropLibrary.mesh(kind), xf, mat)
	else:
		builder.add_mesh(PropLibrary.mesh(kind), xf, mat)
	var size: Vector3 = inf.get("collide", Vector3.ZERO)
	var scl := xf.basis.get_scale().x
	if size != Vector3.ZERO:
		var at: Vector3 = inf.get("collide_at", Vector3.ZERO)
		var rot := xf.basis.orthonormalized()
		var cxf := Transform3D(rot, xf.origin + xf.basis * at + Vector3.UP * size.y * scl * 0.5)
		builder.occlude = false
		builder.collision_box(cxf, size * scl)
		builder.occlude = true
		# Мебель с коллизией — опора и препятствие для следующих предметов и тел
		_last_box = world.add_box(cxf, size * scl)
	# Коллизия частями (караулка): каждая коробка — и препятствие для следующих предметов (опора, стена)
	for part: Array in inf.get("parts", []):
		var psize: Vector3 = (part[0] as Vector3) * scl
		var prot := xf.basis.orthonormalized()
		var pxf := Transform3D(prot, xf.origin + xf.basis * (part[1] as Vector3) + Vector3.UP * psize.y * 0.5)
		builder.collision_box(pxf, psize)
		world.add_box(pxf, psize)
	for g: Array in inf.get("glow", []):
		var far: bool = g.size() > 3 and g[3]
		glows.add(xf * (g[0] as Vector3), g[1] * scl, Glows.Kind.FAR if far else Glows.Kind.NEAR, Glows.FIRE, g[2])
	# Огонь светильника — одинаковый у всех (data/props.gd FLAME): ядро (даёт тёплое пятно) и ореол
	if inf.has("flame"):
		var fl: Dictionary = P.FLAME
		var tip: Vector3 = xf * (inf.flame as Vector3) + Vector3.UP * float(fl.lift) * scl
		glows.add(tip, float(fl.core[0]) * scl, Glows.Kind.NEAR, Glows.FIRE, float(fl.core[1]))
		glows.add(tip, float(fl.halo[0]) * scl, Glows.Kind.NEAR, Glows.FIRE, float(fl.halo[1]), false)
	for sm: Array in inf.get("smoke", []):
		glows.add_smoke(xf * (sm[0] as Vector3), sm[1])
	# Огонь (жаровня): настоящий свет и треск — уровень создаёт их по списку fires после сборки
	if inf.has("fire"):
		var f: Dictionary = inf.fire
		var l: Array = f.get("light", [1.0, 0.8, 5.0])
		fires.append({"light": xf.origin + Vector3.UP * float(l[0]) * scl, "energy": l[1], "range": l[2],
			"sound": f.get("sound", ""), "at": xf.origin + Vector3.UP * 0.8 * scl, "kind": kind})
	# Тень-пятно под предметом (жаровни): общий меш пятен строителя
	if inf.has("blob"):
		builder.blobs.add(xf, PropLibrary.mesh(kind).get_aabb(), float(inf.blob))
	builder.layer = 1
	for al: Array in inf.get("also", []):
		var axf := Transform3D(xf.basis * Basis(Vector3.UP, float(al[2])), xf * (al[1] as Vector3))
		emit(al[0], axf, indoor)


## Тело или другой готовый меш (corpse_placer.gd) — в тот же пакет и реестр подписей.
func emit_mesh(label: String, mesh: Mesh, mat: Material, xf: Transform3D, indoor: bool, many := false) -> void:
	PropRegistry.add_box(label, xf, mesh.get_aabb())
	SceneLog.next_label = label
	builder.layer = LevelBuilder.INTERIOR_LAYER if indoor else 1
	if many:
		builder.add_instance(mesh, xf, mat)
	else:
		builder.add_mesh(mesh, xf, mat)
	builder.layer = 1


## Высота, на которой лежит то, что кладут поверх (записка на подстилке): пол плюс верх плоских и низких
## предметов под точкой.
func rest_height(p: Vector3, up := 1.2) -> float:
	var y := world.floor_at(p, up)
	if is_nan(y):
		return p.y
	for e: Array in placed:
		if e[3]:
			continue
		var xf: Transform3D = e[1]
		var ab: AABB = e[2]
		if absf(xf.origin.y - y) > 0.3:
			continue
		var l := xf.affine_inverse() * p
		if l.x > ab.position.x and l.x < ab.end.x and l.z > ab.position.z and l.z < ab.end.z:
			y = maxf(y, xf.origin.y + minf(ab.end.y, 0.06))
	return y


# ─── Проверки и отчёт ────────────────────────────────────────────────────────

## После расстановки: под каждым предметом на полу опора на месте (не висит и не утоплен больше CHECK_TOL).
func verify() -> Dictionary:
	var hanging := []
	var sunk := []
	for e: Array in placed:
		if e[4] != "floor":
			continue
		var xf: Transform3D = e[1]
		var ab: AABB = e[2]
		var flat: bool = PropLibrary.info(e[0]).get("flat", false)
		var bottom := xf.origin.y + ab.position.y
		var yaw := xf.basis.get_euler().y
		var basis := Basis(Vector3.UP, yaw)
		var pts := [Vector2(0.5, 0.5), Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.15, 0.85), Vector2(0.85, 0.85)]
		for f: Vector2 in pts:
			var w := xf.origin + basis * Vector3(ab.position.x + ab.size.x * f.x, 0.0, ab.position.z + ab.size.z * f.y)
			if world.inside(Vector3(w.x, bottom + 0.5, w.z), 0.0, true):
				continue
			var own: int = e[6] if e.size() > 6 else -1
			var y := world.floor_at(Vector3(w.x, bottom + 0.05, w.z), 0.6, 1.0, flat, own)
			if is_nan(y) or bottom - y > CHECK_TOL:
				hanging.append("%s у %s" % [e[0], _where(xf.origin)])
				break
			if y - bottom > CHECK_TOL:
				sunk.append("%s у %s" % [e[0], _where(xf.origin)])
				break
	return {"hanging": hanging, "sunk": sunk}


func report(title: String) -> String:
	var v := verify()
	var lines := PackedStringArray()
	lines.append("Расстановщик (%s): поставлено %d, сдвинуто %d, пропущено %d, висящих %d, утопленных %d" % [title,
		stats.placed, stats.shifted, (stats.skipped as Array).size(), (v.hanging as Array).size(), (v.sunk as Array).size()])
	for s: String in stats.skipped:
		lines.append("  пропущен: " + s)
	for s: String in stats.moved_notes:
		lines.append("  " + s)
	for s: String in v.hanging:
		lines.append("  ВИСИТ: " + s)
	for s: String in v.sunk:
		lines.append("  УТОПЛЕН: " + s)
	return "\n".join(lines)


func _skip(kind: String, at: Vector3, why: String) -> void:
	(stats.skipped as Array).append("%s у %s — %s" % [kind, _where(at), why])


## Клетка карты квартала (или мировая точка) — для отчёта.
func _where(p: Vector3) -> String:
	if quarter:
		var c := floori(p.x - quarter.x0)
		var r := floori(p.z - quarter.z0)
		if c >= 0 and c < quarter.w and r >= 0 and r < quarter.h:
			return "(%d, %d)" % [c, r]
	return "(%.1f, %.1f)" % [p.x, p.z]


# ─── Вспомогательное ─────────────────────────────────────────────────────────

func _local_aabb(kind: String, scl: float) -> AABB:
	var ab := PropLibrary.mesh(kind).get_aabb()
	var inf := PropLibrary.info(kind)
	if inf.has("size"):
		var s: Vector3 = inf.size
		ab = AABB(Vector3(-s.x * 0.5, ab.position.y, -s.z * 0.5), s)
	# Содержимое (плоды в корзине): земля — начало координат, низ — у контейнера из also
	if inf.get("contents", false):
		for al: Array in inf.get("also", []):
			ab = ab.merge(PropLibrary.mesh(al[0]).get_aabb())
	return AABB(ab.position * scl, ab.size * scl)


## Занимает место (с ним нельзя пересекаться): не плоское, не низкое.
func _is_solid(kind: String) -> bool:
	var inf := PropLibrary.info(kind)
	return not inf.get("flat", false) and not inf.get("low", false)


func _indoor_at(p: Vector3) -> bool:
	if quarter == null:
		return false
	var c := floori(p.x - quarter.x0)
	var r := floori(p.z - quarter.z0)
	return quarter.cell(c, r) in QuarterBuilder.INDOOR


func _is_door(w: Vector3) -> bool:
	var c := floori(w.x - quarter.x0)
	var r := floori(w.z - quarter.z0)
	return quarter.cell(c, r) in QuarterBuilder.DOORS


## Полоса посередине главной дороги: для клеток «+» — ось дороги (по узкому направлению) и её середина.
func _build_road() -> void:
	for r in quarter.h:
		for c in quarter.w:
			if quarter.cell(c, r) != "+":
				continue
			var c0 := c
			while quarter.cell(c0 - 1, r) == "+":
				c0 -= 1
			var c1 := c
			while quarter.cell(c1 + 1, r) == "+":
				c1 += 1
			var r0 := r
			while quarter.cell(c, r0 - 1) == "+":
				r0 -= 1
			var r1 := r
			while quarter.cell(c, r1 + 1) == "+":
				r1 += 1
			var wx := c1 - c0 + 1
			var wz := r1 - r0 + 1
			# Узкое направление — поперёк дороги; на площадках (обе стороны широкие) полосы нет
			# Главная дорога — 3 м; шире (рынок под мостом, площадки) — не полоса
			if wx <= 3 and wx < wz:
				_road[Vector2i(c, r)] = [0, quarter.x0 + (c0 + c1 + 1) * 0.5]
			elif wz <= 3 and wz < wx:
				_road[Vector2i(c, r)] = [2, quarter.z0 + (r0 + r1 + 1) * 0.5]


func _on_road_line(w: Vector3) -> bool:
	var key := Vector2i(floori(w.x - quarter.x0), floori(w.z - quarter.z0))
	if not _road.has(key):
		return false
	var e: Array = _road[key]
	return absf(w[e[0]] - float(e[1])) < ROAD_HALF


## Пересечение двух повёрнутых вокруг Y прямоугольников (теорема о разделяющей оси, 2D).
static func _obb_overlap(pa: Vector3, ya: float, aa: AABB, pb: Vector3, yb: float, ab: AABB) -> bool:
	var ca := _corners(pa, ya, aa)
	var cb := _corners(pb, yb, ab)
	for poly: Array in [ca, cb]:
		for i in 4:
			var e: Vector2 = poly[(i + 1) % 4] - poly[i]
			var n := Vector2(-e.y, e.x)
			var a0 := INF
			var a1 := -INF
			var b0 := INF
			var b1 := -INF
			for v: Vector2 in ca:
				var d := n.dot(v)
				a0 = minf(a0, d)
				a1 = maxf(a1, d)
			for v: Vector2 in cb:
				var d := n.dot(v)
				b0 = minf(b0, d)
				b1 = maxf(b1, d)
			if a1 <= b0 + 0.005 or b1 <= a0 + 0.005:
				return false
	return true


static func _corners(p: Vector3, yaw: float, ab: AABB) -> Array:
	var basis := Basis(Vector3.UP, yaw)
	var out := []
	for f: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var w := p + basis * Vector3(ab.position.x + ab.size.x * f.x, 0.0, ab.position.z + ab.size.z * f.y)
		out.append(Vector2(w.x, w.z))
	return out
