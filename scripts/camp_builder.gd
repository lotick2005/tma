class_name CampBuilder
extends RefCounted
## Постройки лагеря (уровень 2) по строкам data/level_2_camp.gd: дома с дверями, окнами, перегородками и крышей, навесы на
## столбах, частокол, вышка. Всё параллельно осям, метры уровня. Меши и коллизии — через LevelBuilder.
##
## Дом: {"rect": [x0, z0, x1, z1] снаружи, "h": до карниза, "look": вид стен (LOOKS), "doors": [[сторона n/s/w/e, от, до,
## низ, верх], …] — от западного или северного угла, "windows": то же с решёткой, "inner": [["x" или "z", где, от, до,
## [[от, до, низ, верх], …]], …] — перегородки, "open": какие стены не ставить ("nw"), "roof": вид крыши, "floor": пол}.
## Крыша: ["gable", "x" или "z" — конёк вдоль, подъём, свес] или ["shed", куда спускается n/s/w/e, подъём, свес].

const T := 0.3
## Наружный слой стены; остальное — внутренний, его не освещает небо (LevelBuilder.INTERIOR_LAYER).
const SKIN := 0.17
const INNER_T := 0.16
## Толщина крыши над карнизом.
const LIFT := 0.12
## Верх тёмной полосы понизу, м.
const DADO := 0.92
## Вид стен: [понизу, выше] снаружи и внутри — имена материалов уровня.
const LOOKS := {
	"barrack": ["dado", "plaster", "dado", "plaster"], "tavern": ["stone", "ochre", "dado", "ochre"],
	"red": ["dado", "ochre", "crimson", "crimson"], "stone": ["ashlar", "ashlar", "stone", "stone"], "plank": ["wood", "wood", "wood", "wood"],
}

var _b: LevelBuilder
var _m: Dictionary
## Двери: [середина порога, наружу] — уровню (занавески, навмеш, проверки).
var doors := []


func _init(b: LevelBuilder, mats: Dictionary) -> void:
	_b = b
	_m = mats


# ─── Дом ─────────────────────────────────────────────────────────────────────

func house(s: Dictionary) -> void:
	var r: Array = s.rect
	var h: float = s.get("h", 2.6)
	var look: Array = LOOKS[s.get("look", "barrack")]
	var open: String = s.get("open", "")
	for side: String in ["n", "s", "w", "e"]:
		if side in open:
			continue
		var holes := []
		for d: Array in s.get("doors", []):
			if d[0] == side:
				holes.append([d[1], d[2], d[3], d[4], "door"])
		for d: Array in s.get("windows", []):
			if d[0] == side:
				holes.append([d[1], d[2], d[3], d[4], "window"])
		_outer(side, r, h, holes, look, open)
	for p: Array in s.get("inner", []):
		_inner(p, h, look)
	if s.has("floor"):
		var was := _b.layer
		_b.layer = LevelBuilder.INTERIOR_LAYER
		_b.box_between(Vector3(r[0], -0.1, r[1]), Vector3(r[2], 0.03, r[3]), _m[s.floor], 1.6)
		_b.layer = was
	if s.has("roof"):
		_roof(s.roof, r, h, look, open)


func _outer(side: String, r: Array, h: float, holes: Array, look: Array, open: String) -> void:
	var along_x := side in ["n", "s"]
	var a: float = r[0] if along_x else r[1] + (0.0 if "n" in open else T)
	var b: float = r[2] if along_x else r[3] - (0.0 if "s" in open else T)
	var face: float = {"n": r[1], "s": r[3], "w": r[0], "e": r[2]}[side]
	var into := 1.0 if side in ["n", "w"] else -1.0
	# Отверстия считаются от угла дома, а боковая стена начинается за толщиной передней
	var zero: float = r[0] if along_x else r[1]
	for p: Array in _pieces(a, b, zero, 0.0, h, holes):
		_leaf(along_x, p, face, face + into * SKIN, look[0], look[1], 1)
		_leaf(along_x, p, face + into * SKIN, face + into * T, look[2], look[3], LevelBuilder.INTERIOR_LAYER)
		var lo := _at(along_x, p[0], p[2], minf(face, face + into * T))
		var hi := _at(along_x, p[1], p[3], maxf(face, face + into * T))
		_b.collision_box(Transform3D(Basis(), (lo + hi) * 0.5), hi - lo)
	for o: Array in holes:
		_frame(along_x, zero + float(o[0]), zero + float(o[1]), o[2], o[3], face, into, o[4])
		if o[4] == "door":
			doors.append([_at(along_x, zero + (float(o[0]) + float(o[1])) * 0.5, 0.0, face + into * T * 0.5), _at(along_x, 0.0, 0.0, -into)])


func _inner(p: Array, h: float, look: Array) -> void:
	var along_x: bool = p[0] == "x"
	var holes: Array = (p[4] if p.size() > 4 else []).map(func(o: Array) -> Array: return o + ["inner"])
	var at: float = p[1]
	for q: Array in _pieces(p[2], p[3], p[2], 0.0, p[5] if p.size() > 5 else h, holes):
		_leaf(along_x, q, at - INNER_T * 0.5, at + INNER_T * 0.5, look[2], look[3], LevelBuilder.INTERIOR_LAYER)
		var lo := _at(along_x, q[0], q[2], at - INNER_T * 0.5)
		var hi := _at(along_x, q[1], q[3], at + INNER_T * 0.5)
		_b.collision_box(Transform3D(Basis(), (lo + hi) * 0.5), hi - lo)
	for o: Array in holes:
		_frame(along_x, float(p[2]) + float(o[0]), float(p[2]) + float(o[1]), o[2], o[3], at - INNER_T * 0.5, 1.0, "inner")


## Стена от a до b с отверстиями → глухие куски [от, до, низ, верх].
static func _pieces(a: float, b: float, zero: float, y0: float, y1: float, holes: Array) -> Array:
	var out := []
	var hs := holes.duplicate()
	hs.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var x := a
	for o: Array in hs:
		var o0 := zero + float(o[0])
		var o1 := zero + float(o[1])
		if o0 > x + 0.01:
			out.append([x, o0, y0, y1])
		if float(o[2]) > y0 + 0.01:
			out.append([o0, o1, y0, o[2]])
		if float(o[3]) < y1 - 0.01:
			out.append([o0, o1, o[3], y1])
		x = o1
	if b > x + 0.01:
		out.append([x, b, y0, y1])
	return out


static func _at(along_x: bool, along: float, y: float, across: float) -> Vector3:
	return Vector3(along, y, across) if along_x else Vector3(across, y, along)


## Слой стены: понизу один материал, выше — другой.
func _leaf(along_x: bool, p: Array, c0: float, c1: float, low: String, up: String, layer: int) -> void:
	var was := _b.layer
	_b.layer = layer
	for part: Array in [[p[2], minf(p[3], DADO), low], [maxf(p[2], DADO), p[3], up]]:
		if float(part[1]) > float(part[0]) + 0.01:
			_b.box_between(_at(along_x, p[0], part[0], c0), _at(along_x, p[1], part[1], c1), _m[part[2]], 1.6, false)
	_b.layer = was


## Косяки и перемычка; у окна — прутья.
func _frame(along_x: bool, a: float, b: float, y0: float, y1: float, face: float, into: float, kind: String) -> void:
	var w := 0.09
	var deep := (T if kind != "inner" else INNER_T) + 0.05
	var c0 := face - into * 0.025
	var c1 := c0 + into * deep
	var parts := [[a - 0.02, a + w, y0, y1], [b - w, b + 0.02, y0, y1], [a - 0.08, b + 0.08, y1 - 0.1, y1 + 0.02]]
	if kind == "window":
		parts.append([a - 0.05, b + 0.05, y0 - 0.02, y0 + 0.06])
		var n := maxi(int((b - a) / 0.22), 1)
		for i in range(1, n):
			var x := lerpf(a, b, float(i) / n)
			_b.box_between(_at(along_x, x - 0.02, y0, face + into * 0.12), _at(along_x, x + 0.02, y1, face + into * 0.16), _m.iron, 1.0, false)
	for p: Array in parts:
		_b.box_between(_at(along_x, p[0], p[2], c0), _at(along_x, p[1], p[3], c1), _m.beam, 1.0, false)


# ─── Крыши и навесы ──────────────────────────────────────────────────────────

func _roof(f: Array, r: Array, h: float, look: Array, open: String) -> void:
	# Крыша лежит на стенах: низ плиты — на карнизе
	var wall := h
	h += LIFT
	var rise: float = f[2]
	var over: float = f[3]
	var x0: float = r[0]
	var z0: float = r[1]
	var x1: float = r[2]
	var z1: float = r[3]
	var mat: String = f[4] if f.size() > 4 else "tiles"
	if f[0] == "shed":
		# Односкатная: спускается к стороне f[1]
		var top := h + rise
		var c := {"n": [h, h, top, top], "s": [top, top, h, h], "w": [h, top, top, h], "e": [top, h, h, top]}[f[1]] as Array
		slab([Vector3(x0 - over, c[0], z0 - over), Vector3(x1 + over, c[1], z0 - over), Vector3(x1 + over, c[2], z1 + over),
			Vector3(x0 - over, c[3], z1 + over)], 0.1, _m[mat], _m.under)
		return
	var along_x: bool = f[1] == "x"
	var a0 := (x0 if along_x else z0) - over * 0.7
	var a1 := (x1 if along_x else z1) + over * 0.7
	var c0 := z0 if along_x else x0
	var c1 := z1 if along_x else x1
	var mid := (c0 + c1) * 0.5
	var slope := rise / ((c1 - c0) * 0.5)
	var ridge := h + rise
	for side: Array in [[c0, -1.0], [c1, 1.0]]:
		var eave := float(side[0]) + float(side[1]) * over
		var low := h - slope * over
		slab([_at(along_x, a0, ridge, mid), _at(along_x, a1, ridge, mid), _at(along_x, a1, low, eave), _at(along_x, a0, low, eave)], 0.11,
			_m[mat], _m.under)
	# Конёк
	_b.box_between(_at(along_x, a0, ridge - 0.05, mid - 0.13), _at(along_x, a1, ridge + 0.08, mid + 0.13), _m[mat], 1.0, false)
	# Фронтоны: снаружи и изнутри
	for end: Array in [[x0 if along_x else z0, 1.0, "w" if along_x else "n"], [x1 if along_x else z1, -1.0, "e" if along_x else "s"]]:
		if String(end[2]) in open and f.size() > 5:
			continue
		var e: float = end[0]
		var d: float = end[1]
		for lf: Array in [[0.0, SKIN, look[1], 1], [SKIN, T, look[3], LevelBuilder.INTERIOR_LAYER]]:
			var was := _b.layer
			_b.layer = lf[3]
			_gable(along_x, e + d * float(lf[0]), e + d * float(lf[1]), c0, c1, wall - 0.02, wall + rise, _m[lf[2]])
			_b.layer = was
	# Стропила: затяжки поперёк
	var was_l := _b.layer
	_b.layer = LevelBuilder.INTERIOR_LAYER
	var n := maxi(int((a1 - a0) / 1.7), 1)
	for i in range(1, n):
		var x := lerpf(a0, a1, float(i) / n)
		_b.box_between(_at(along_x, x - 0.06, wall - 0.1, c0 + 0.1), _at(along_x, x + 0.06, wall + 0.04, c1 - 0.1), _m.beam, 1.2, false)
	_b.layer = was_l


func _gable(along_x: bool, e0: float, e1: float, c0: float, c1: float, h: float, ridge: float, mat: Material) -> void:
	var mid := (c0 + c1) * 0.5
	var pts := []
	for e: float in [e0, e1]:
		pts.append_array([_at(along_x, e, h, c0), _at(along_x, e, h, c1), _at(along_x, e, ridge, mid), _at(along_x, e, ridge, mid)])
	# _at ставит первую координату вдоль конька, вторую — поперёк
	var mesh := PsxMesh.hexahedron(pts, 1.6)
	_b.add_mesh(mesh, Transform3D(), mat)


## Наклонная плита: верх — mat, низ — under (внутренний слой). q — верхняя грань, четыре угла по кругу.
func slab(q: Array, thick: float, mat: Material, under: Material, collide := true) -> void:
	var n := ((q[1] - q[0]) as Vector3).cross(q[3] - q[0]).normalized()
	if n.y < 0.0:
		n = -n
	var low := q.map(func(p: Vector3) -> Vector3: return p - n * thick)
	var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	PsxMesh._quad_grid(st, q, n, 1.5, 1.4)
	for i in 4:
		var k := (i + 1) % 4
		PsxMesh._quad(st, [q[i], q[k], low[k], low[i]], ((q[i] + q[k]) as Vector3) * 0.5 - mid, 1.5)
	_b.add_mesh(st.commit(), Transform3D(), mat)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	PsxMesh._quad_grid(st2, low, -n, 1.5, 1.4)
	var was := _b.layer
	_b.layer = LevelBuilder.INTERIOR_LAYER
	_b.add_mesh(st2.commit(), Transform3D(), under)
	_b.layer = was
	if collide:
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array(q + low)
		_b.collision_shape(shape, Transform3D())
	# Небо под крышу не светит и в запечённом свете
	var lo: Vector3 = low[0]
	var hi: Vector3 = q[0]
	for p: Vector3 in q + low:
		lo = lo.min(p)
		hi = hi.max(p)
	_b._occ_boxes.append([Transform3D(Basis(), Vector3((lo.x + hi.x) * 0.5, lo.y + 0.06, (lo.z + hi.z) * 0.5)), Vector3(hi.x - lo.x, 0.12, hi.z - lo.z)])


## Навес на столбах вдоль стороны: {"rect", "low": столбы у этой стороны, "h", "rise", "step", "mat"}.
func porch(s: Dictionary) -> void:
	var r: Array = s.rect
	var h: float = s.h
	var side: String = s.low
	_roof(["shed", side, s.rise, s.get("over", 0.15), s.get("mat", "tiles")], r, h, LOOKS.barrack, "")
	var along_x := side in ["n", "s"]
	var a: float = r[0] if along_x else r[1]
	var b: float = r[2] if along_x else r[3]
	var c: float = {"n": r[1], "s": r[3], "w": r[0], "e": r[2]}[side]
	var n := maxi(roundi((b - a) / float(s.get("step", 2.4))), 1)
	for i in n + 1:
		var x := lerpf(a + 0.1, b - 0.1, float(i) / n)
		post(_at(along_x, x, 0.0, c), h - 0.05, 0.17)
	_b.box_between(_at(along_x, a, h - 0.12, c - 0.07), _at(along_x, b, h + 0.03, c + 0.07), _m.beam, 1.2, false)


func post(at: Vector3, h: float, w := 0.16, collide := true) -> void:
	_b.box(at, Vector3(w, h, w), _m.beam, 1.0, collide)


# ─── Частокол, вышка ─────────────────────────────────────────────────────────

static var _panel: ArrayMesh


## Два метра частокола: восемь заострённых брёвен.
static func _stakes() -> ArrayMesh:
	if _panel:
		return _panel
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var h := rng.randf_range(2.25, 2.7)
		var at := Vector3(-0.875 + i * 0.25, 0.0, rng.randf_range(-0.025, 0.025))
		var lean := Vector3(rng.randf_range(-0.03, 0.03), 0.0, rng.randf_range(-0.03, 0.03))
		var ring := func(y: float, rad: float, k: int) -> Vector3:
			var an := TAU * (k + 0.5) / 5.0
			return at + lean * y + Vector3(cos(an) * rad, y, sin(an) * rad)
		for k in 5:
			var out := Vector3(cos(TAU * (k + 1.0) / 5.0), 0.0, sin(TAU * (k + 1.0) / 5.0))
			PsxMesh._quad_grid(st, [ring.call(0.0, 0.13, k), ring.call(0.0, 0.13, k + 1), ring.call(h - 0.3, 0.115, k + 1), ring.call(h - 0.3, 0.115, k)], out, 0.8, 1.3)
			PsxMesh._quad(st, [ring.call(h - 0.3, 0.115, k), ring.call(h - 0.3, 0.115, k + 1), ring.call(h, 0.01, k + 1), ring.call(h, 0.01, k)], out, 0.8)
	# Две перекладины изнутри
	var bars := PsxMesh.box(Vector3(2.0, 0.09, 0.06), 0.8)
	for y: float in [0.7, 1.75]:
		st.append_from(bars, 0, Transform3D(Basis(), Vector3(0.0, y, 0.15)))
	_panel = st.commit()
	return _panel


## Частокол от a до b (x, z); перекладины — слева по ходу. gaps — какие звенья выломаны.
func palisade(a: Vector2, b: Vector2, gaps := []) -> void:
	var d := b - a
	var n := maxi(roundi(d.length() / 2.0), 1)
	var yaw := atan2(-d.y, d.x)
	var step := d.length() / n
	for i in n:
		if i in gaps:
			continue
		var c := a + d * (i + 0.5) / n
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(step / 2.0, 1.0, 1.0)), Vector3(c.x, -0.06, c.y))
		_b.add_instance(_stakes(), xf, _m.stake)
		_b.collision_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, 1.25, c.y)), Vector3(step, 2.5, 0.26))


## Сторожевая вышка: площадка top на четырёх столбах, перила, крыша; лестница — у стороны ladder ("e").
## Вернёт {"foot", "n", "top"} — подъём для героя (Player.ladders).
func tower(s: Dictionary) -> Dictionary:
	var r: Array = s.rect
	var top: float = s.top
	var full := top + 2.15
	for x: float in [r[0] + 0.1, r[2] - 0.1]:
		for z: float in [r[1] + 0.1, r[3] - 0.1]:
			post(Vector3(x, 0.0, z), full, 0.2)
	_b.box_between(Vector3(r[0] - 0.05, top - 0.12, r[1] - 0.05), Vector3(r[2] + 0.05, top, r[3] + 0.05), _m.wood, 1.2)
	for y: float in [top - 0.3]:
		for z: float in [r[1] + 0.1, r[3] - 0.1]:
			_b.box_between(Vector3(r[0], y, z - 0.06), Vector3(r[2], y + 0.18, z + 0.06), _m.beam, 1.0, false)
	# Крест-накрест между столбами: устойчиво и видно, что римляне
	for z: float in [r[1] + 0.1, r[3] - 0.1]:
		for k: float in [1.0, -1.0]:
			var a := Vector3(r[0] + 0.1, 0.3 if k > 0.0 else top - 0.4, z)
			var c := Vector3(r[2] - 0.1, top - 0.4 if k > 0.0 else 0.3, z)
			_beam(a, c, 0.09)
	# Перила: с трёх сторон — щит из досок, со стороны лестницы — проём
	var rail := 0.95
	_b.box_between(Vector3(r[0], top, r[1] - 0.04), Vector3(r[2], top + rail, r[1] + 0.05), _m.stake, 1.0)
	_b.box_between(Vector3(r[0], top, r[3] - 0.05), Vector3(r[2], top + rail, r[3] + 0.04), _m.stake, 1.0)
	_b.box_between(Vector3(r[0] - 0.04, top, r[1]), Vector3(r[0] + 0.05, top + rail, r[3]), _m.stake, 1.0)
	var mid := (float(r[1]) + float(r[3])) * 0.5
	_b.box_between(Vector3(r[2] - 0.05, top, r[1]), Vector3(r[2] + 0.04, top + rail, mid - 0.42), _m.stake, 1.0)
	_b.box_between(Vector3(r[2] - 0.05, top, mid + 0.42), Vector3(r[2] + 0.04, top + rail, r[3]), _m.stake, 1.0)
	_roof(["gable", "z", 0.75, 0.3, "shingle"], r, full, LOOKS.plank, "nswe")
	return {"foot": Vector3(float(r[2]) + 0.05, 0.0, mid), "n": Vector3.RIGHT, "top": top}


func _beam(a: Vector3, b: Vector3, w: float) -> void:
	var mesh := PsxMesh.box(Vector3(w, w, a.distance_to(b)), 1.0)
	_b.add_mesh(mesh, Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5), _m.beam)
