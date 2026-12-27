class_name BreakoutTrail
extends RefCounted
## Тропа прорыва (уровень 1, data/level_1_western_street.gd BREAKOUT): ущелье от ступеней за щелью на север.
## Ось — сглаженная ломаная; s — метры вдоль неё от северного конца щели (первые stairs м — ступени, их строит уровень).
## Видимые стены — рваная скала, наружу от прохода; коллизия — гладкая: бегущий герой ни за что не цепляется.
## Провал под мостками — без пола; доски мостков — отдельные узлы (их роняет scripts/breakout.gd).

const STEP := 0.25
## Дно — уступами: ровная площадка, потом короткий подъём (предметы стоят на ровном; через уступ герой перешагивает), м.
const LEDGE := 3.2
const LEDGE_RAMP := 0.6
## Высоты рядов сетки стен, м; ниже 0 — подвал стены.
const ROWS := [-0.8, 0.0, 0.7, 1.4, 2.2, 3.1, 4.1, 5.2]
## Расселина: полуширина, верх, глубина, м.
const CRACK_HALF := 0.42
const CRACK_TOP := 2.2
const CRACK_DEPTH := 1.5

var length := 0.0
var stairs := 0.0
var start := Vector3.ZERO
var _spec: Dictionary
var _pts := PackedVector3Array()
var _half := PackedFloat32Array()
var _s := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _rise := 0.0
var _steps := 1


## start — середина тропы у северного конца щели, на уровне земли; stairs — длина ступеней, rise — их подъём, steps — число.
func _init(spec: Dictionary, start_at: Vector3, stairs_len: float, rise: float, steps: int) -> void:
	_spec = spec
	start = start_at
	stairs = stairs_len
	_rise = rise
	_steps = steps
	_noise.seed = 41
	_noise.frequency = 0.21
	_noise.fractal_octaves = 2
	var pts: Array = [[0.0, 0.0, 0.0, 1.2], [0.0, -stairs_len * 0.5, rise * 0.5, 1.2]]
	pts.append_array(spec.trail)
	# Сглаженная ось (Catmull-Rom), потом — отсчёты через STEP
	var raw: Array = []
	for i in range(0, pts.size() - 1):
		var p0: Array = pts[maxi(i - 1, 0)]
		var p1: Array = pts[i]
		var p2: Array = pts[i + 1]
		var p3: Array = pts[mini(i + 2, pts.size() - 1)]
		for k in 24:
			var t := k / 24.0
			raw.append([Vector3(cubic_interpolate(p1[0], p2[0], p0[0], p3[0], t), lerpf(p1[2], p2[2], t),
				cubic_interpolate(p1[1], p2[1], p0[1], p3[1], t)), lerpf(p1[3], p2[3], smoothstep(0.0, 1.0, t))])
	var last: Array = pts[-1]
	raw.append([Vector3(last[0], last[2], last[1]), last[3]])
	var total := 0.0
	var next := 0.0
	for i in raw.size() - 1:
		var a: Vector3 = raw[i][0]
		var b: Vector3 = raw[i + 1][0]
		var d := Vector2(b.x - a.x, b.z - a.z).length()
		while next <= total + d and d > 0.0:
			var t := (next - total) / d
			_pts.append(start + a.lerp(b, t))
			_half.append(lerpf(raw[i][1], raw[i + 1][1], t))
			_s.append(next)
			next += STEP
		total += d
	length = _s[-1]


# ─── Где что ─────────────────────────────────────────────────────────────────

func _at(s: float) -> Array:
	var x := clampf(s / STEP, 0.0, _pts.size() - 1.001)
	return [int(x), x - int(x)]


## Точка на оси, на земле. Дальше начала (s < 0) — по прямой назад.
func point(s: float, side := 0.0) -> Vector3:
	var e := _at(s)
	var p := _pts[e[0]].lerp(_pts[e[0] + 1], e[1])
	if s < 0.0:
		p.z -= s
	p.y = start.y + step_height(s) if s < stairs else _ledge_y(s)
	return p + right(s) * side


## Высота дна за ступенями: уступами; над провалом — прямая между краями (мостки).
func _ledge_y(s: float) -> float:
	var g0: float = _spec.bridge[0]
	var g1: float = _spec.bridge[1]
	if s > g0 and s < g1:
		return lerpf(_ledge_y(g0), _ledge_y(g1), (s - g0) / (g1 - g0))
	var k := floorf((s - stairs) / LEDGE)
	var f := (s - stairs) - k * LEDGE
	var e := _at(stairs + k * LEDGE + LEDGE * clampf((f - LEDGE + LEDGE_RAMP) / LEDGE_RAMP, 0.0, 1.0))
	return lerpf(_pts[e[0]].y, _pts[e[0] + 1].y, e[1])


## Ближайшее к s место, где предмет длиной 2·margin стоит ровно: середина ступени или площадки.
func flat_s(s: float, margin := 0.4) -> float:
	var from := 0.0
	var size := stairs / _steps
	var room := size
	if s >= stairs:
		from = stairs
		size = LEDGE
		room = LEDGE - LEDGE_RAMP
	var k := floorf((s - from) / size)
	var lo := from + k * size + minf(margin, room * 0.5)
	return clampf(s, lo, maxf(lo, from + k * size + room - margin))


## Высота ступеней на s (для ног и капсул святых): ступень целиком.
func step_height(s: float) -> float:
	return 0.0 if s < 0.0 else _rise * minf(floorf(s / stairs * _steps) + 1.0, _steps) / _steps


## Плавная высота пути: по ней едут капсулы святых (ступни ставит SaintBody).
func smooth_y(s: float) -> float:
	if s < stairs:
		return start.y + clampf(_rise * (s + stairs / _steps * 0.5) / stairs, 0.0, _rise)
	return _ledge_y(s)


func forward(s: float) -> Vector3:
	var e := _at(s)
	var i: int = clampi(e[0], 1, _pts.size() - 3)
	var d := _pts[i + 1] - _pts[i - 1]
	if e[1] > 0.0:
		d = d.lerp(_pts[i + 2] - _pts[i], e[1])
	d.y = 0.0
	return d.normalized()


func right(s: float) -> Vector3:
	return forward(s).cross(Vector3.UP)


func half(s: float) -> float:
	var e := _at(s)
	return lerpf(_half[e[0]], _half[e[0] + 1], e[1])


## Где на тропе точка p: (s, поперёк). hint — прошлое s (ищет рядом), меньше 0 — по всей длине.
func locate(p: Vector3, hint := -1.0) -> Vector2:
	var from := 0
	var to := _pts.size() - 1
	if hint >= 0.0:
		from = clampi(int((hint - 4.0) / STEP), 0, to)
		to = clampi(int((hint + 6.0) / STEP) + 1, from + 1, _pts.size() - 1)
	var best := 1e9
	var at := from
	for i in range(from, to + 1):
		var d := Vector2(p.x - _pts[i].x, p.z - _pts[i].z).length_squared()
		if d < best:
			best = d
			at = i
	var s := _s[at]
	var off := p - _pts[at]
	off.y = 0.0
	s += off.dot(forward(s))
	return Vector2(s, (p - point(maxf(s, 0.0))).dot(right(s)))


# ─── Сборка ──────────────────────────────────────────────────────────────────

func build(b: LevelBuilder, mats: Dictionary) -> void:
	var st := _stations()
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := PackedVector3Array()
	var gap0: float = _spec.bridge[0]
	var gap1: float = _spec.bridge[1]
	for i in st.size() - 1:
		var s0: float = st[i]
		var s1: float = st[i + 1]
		var mid := (s0 + s1) * 0.5
		var hole := mid > gap0 and mid < gap1
		# Ступени (и скала справа от них) уже есть: здесь только западная стена
		var on_stairs := s1 <= stairs - 0.5
		if not hole and not on_stairs:
			_floor(ground, s0, s1)
			var fa := [_edge(s0, -1.0), _edge(s0, 1.0), _edge(s1, 1.0), _edge(s1, -1.0)]
			_solid_quad(solid, fa[0], fa[1], fa[2], fa[3])
		for side in ([-1.0] if on_stairs else [-1.0, 1.0]):
			_wall(rock, s0, s1, side, hole)
			var a := _edge(s0, side) - Vector3.UP * 1.0
			var c := _edge(s1, side) - Vector3.UP * 1.0
			_solid_quad(solid, a, c, c + Vector3.UP * 7.0, a + Vector3.UP * 7.0)
	_crack(rock)
	_chasm_ends(rock)
	rock.generate_normals()
	ground.generate_normals()
	_add_parts(b, rock.commit(), mats.rock)
	_add_parts(b, ground.commit(), mats.earth)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	b.collision_shape(shape, Transform3D())


## Меш — кусками по PART м: на один меш движок светит не больше восьми огней, а у тропы их больше.
const PART := 10.0


func _add_parts(b: LevelBuilder, mesh: ArrayMesh, mat: Material) -> void:
	var src := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pts.size()))
	var parts := {}
	for t in range(0, idx.size(), 3):
		var z := (pts[idx[t]].z + pts[idx[t + 1]].z + pts[idx[t + 2]].z) / 3.0
		var key := floori(z / PART)
		if not parts.has(key):
			parts[key] = SurfaceTool.new()
			parts[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			var v := idx[t + k]
			parts[key].set_normal(nrm[v])
			parts[key].set_uv(uvs[v])
			parts[key].add_vertex(pts[v])
	b.chunk = PART
	for key in parts:
		b.add_mesh(parts[key].commit(), Transform3D(), mat)
	b.chunk = 0.0


## Линии сетки вдоль тропы: через метр, плюс края расселины и провала.
func _stations() -> Array:
	var out := []
	var s := 0.0
	while s < stairs - 0.8:
		out.append(s)
		s += 1.0
	s = stairs
	while s < length:
		for e: float in [0.0, (LEDGE - LEDGE_RAMP) / 3.0, (LEDGE - LEDGE_RAMP) * 2.0 / 3.0, LEDGE - LEDGE_RAMP]:
			if s + e < length:
				out.append(s + e)
		s += LEDGE
	out.append(length)
	var hs: float = _spec.hands[0]
	for extra: float in [stairs - 0.6, hs - CRACK_HALF, hs + CRACK_HALF, float(_spec.bridge[0]), float(_spec.bridge[1])]:
		for k in range(out.size() - 1, -1, -1):
			if absf(float(out[k]) - extra) < 0.3:
				out.remove_at(k)
		out.append(extra)
	out.sort()
	return out


func _edge(s: float, side: float) -> Vector3:
	return _ground(s) + right(s) * side * half(s)


func _ground(s: float) -> Vector3:
	var p := point(s)
	if s < stairs:
		p.y = start.y + _rise * maxf(s, 0.0) / stairs - 0.04
	return p


func _floor(st: SurfaceTool, s0: float, s1: float) -> void:
	var u := [-1.35, -1.0, 0.0, 1.0, 1.35]
	for k in u.size() - 1:
		var q := []
		for e: Array in [[s0, u[k]], [s1, u[k]], [s1, u[k + 1]], [s0, u[k + 1]]]:
			var p := _ground(e[0]) + right(e[0]) * half(e[0]) * float(e[1])
			# Дно ровное (предметы стоят по видимому), у подножия стен поднимается
			p.y += 0.16 if absf(e[1]) > 1.0 else 0.0
			q.append(p)
		_quad(st, q, Vector3.UP, 2.0)


## Вершина стены: ряд — высота, наружу — рвано, внутрь прохода не выходит (выше роста — может нависать).
func _wall_point(s: float, row: int, side: float) -> Vector3:
	var h: float = ROWS[row]
	var out := 0.06
	if h > 0.0:
		var n := _noise.get_noise_2d(s * 2.4 + side * 61.0, h * 3.2)
		out = 0.12 + 0.1 * h + 0.55 * maxf(n + 0.25, 0.0) * minf(h, 1.4)
		if h > 2.4:
			out -= 0.5 * maxf(-n, 0.0) + 0.25
	var top := 1.0 + 0.55 * _noise.get_noise_2d(s * 0.9, side * 17.0)
	return _edge(s, side) + right(s) * side * out + Vector3.UP * (h if h < 2.3 else 2.2 + (h - 2.2) * top)


func _wall(st: SurfaceTool, s0: float, s1: float, side: float, hole: bool) -> void:
	var inward := -right((s0 + s1) * 0.5) * side
	var hs: float = _spec.hands[0]
	var crack: bool = side == float(_spec.hands[1]) and (s0 + s1) * 0.5 > hs - CRACK_HALF and (s0 + s1) * 0.5 < hs + CRACK_HALF
	for r in ROWS.size() - 1:
		if crack and ROWS[r] >= 0.0 and ROWS[r + 1] <= CRACK_TOP + 0.01:
			continue
		_quad(st, [_wall_point(s0, r, side), _wall_point(s1, r, side), _wall_point(s1, r + 1, side), _wall_point(s0, r + 1, side)],
			inward, 3.0)
	if hole:
		var depth := Vector3.UP * float(_spec.chasm_depth)
		var a := _wall_point(s0, 0, side)
		var c := _wall_point(s1, 0, side)
		for k in 3:
			_quad(st, [a - depth * (k + 1) / 3.0, c - depth * (k + 1) / 3.0, c - depth * k / 3.0, a - depth * k / 3.0], inward, 3.0)
	# Край сверху — от стены наружу
	var last := ROWS.size() - 1
	var ta := _wall_point(s0, last, side)
	var tc := _wall_point(s1, last, side)
	var o := right((s0 + s1) * 0.5) * side * 3.0
	_quad(st, [ta, tc, tc + o + Vector3.DOWN * 0.4, ta + o + Vector3.DOWN * 0.4], Vector3.UP, 3.0)


## Расселина: щели по бокам, задняя стенка и потолок — чёрная глубина, из неё тянутся руки.
func _crack(st: SurfaceTool) -> void:
	var hs: float = _spec.hands[0]
	var side: float = _spec.hands[1]
	var o := right(hs) * side * CRACK_DEPTH
	var fw := forward(hs)
	var s0 := hs - CRACK_HALF
	var s1 := hs + CRACK_HALF
	var a := _wall_point(s0, 1, side)
	var c := _wall_point(s1, 1, side)
	var up := 4
	var ta := _wall_point(s0, up, side)
	var tc := _wall_point(s1, up, side)
	var back_a := a + o + fw * 0.22
	var back_c := c + o - fw * 0.22
	var top := Vector3.UP * CRACK_TOP
	_quad(st, [a, back_a, back_a + top, ta], fw, 3.0)
	_quad(st, [c, back_c, back_c + top, tc], -fw, 3.0)
	_quad(st, [back_a, back_c, back_c + top, back_a + top], -o, 3.0)
	_quad(st, [ta, tc, back_c + top, back_a + top], Vector3.DOWN, 3.0)
	_quad(st, [a, c, back_c, back_a], Vector3.UP, 3.0)


## Торцы и дно провала.
func _chasm_ends(st: SurfaceTool) -> void:
	var depth := Vector3.UP * float(_spec.chasm_depth)
	var low := []
	for k in 2:
		var s: float = _spec.bridge[k]
		var l := _edge(s, -1.3)
		var r := _edge(s, 1.3)
		var into := forward(s) * (1.0 if k == 0 else -1.0)
		for j in 3:
			_quad(st, [l - depth * (j + 1) / 3.0, r - depth * (j + 1) / 3.0, r - depth * j / 3.0, l - depth * j / 3.0], into, 3.0)
		low.append_array([l - depth, r - depth])
	_quad(st, [low[0], low[1], low[3], low[2]], Vector3.UP, 3.0)


func _solid_quad(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	out.append_array(PackedVector3Array([a, b, c, a, c, d]))


## Четырёхугольник лицом к out; текстура — по ближайшей плоскости.
func _quad(st: SurfaceTool, q: Array, out: Vector3, tile: float) -> void:
	var a: Vector3 = q[0]
	var b: Vector3 = q[1]
	var c: Vector3 = q[2]
	var d: Vector3 = q[3]
	var order := [a, b, c, a, c, d]
	if (c - a).cross(b - a).dot(out) < 0.0:
		order = [a, c, b, a, d, c]
	var n := (c - a).cross(b - a).abs()
	for p: Vector3 in order:
		var uv := Vector2(p.x, -p.y)
		if n.y >= n.x and n.y >= n.z:
			uv = Vector2(p.x, p.z)
		elif n.x >= n.z:
			uv = Vector2(p.z, -p.y)
		st.set_uv(uv / tile)
		st.add_vertex(p)
