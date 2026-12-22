class_name Robe
extends RefCounted
## Подол и нижний край покрывала святого на своих костях. У моделей ткань была привязана к ногам: одна нога тащила
## весь подол, другая торчала сквозь него. Здесь вокруг бёдер встаёт кольцо из COLUMNS столбиков по два звена, ткань
## перевешена на них, а ноги (отдельные трубки внутри) — только на свои кости. Сами модели на диске не меняются.
## Движение: каждый столбик — две точки на пружинах; висит от таза, отстаёт, качается, ноги выталкивают его наружу.

const COLUMNS := 10
## Модель → [пояс (верх кольца), середина, край подола], м по модели.
const ROWS := {"saint_a": [0.96, 0.52, 0.17], "saint_b": [0.84, 0.46, 0.15], "saint_c": [0.87, 0.48, 0.15],
	"hero": [0.86, 0.74, 0.617]}
## Ноги ищутся до этой высоты и не дальше этого от оси ноги, м: у длинной одежды — LEG_TUBE, у туники героя — выше
## и шире (ноги под ней — отдельные трубки, икры не в середине кости).
const LEG_TUBES := {"hero": [0.68, 0.14]}
const LEG_TUBE := [0.6, 0.085]
## Пружина точек (средняя, край): жёсткость 1/с, затухание, доля скорости, на которую ткань отстаёт на ходу.
const OMEGA := [11.0, 8.0]
const DAMP := [0.55, 0.42]
const DRAG := [0.12, 0.22]
const LEG_GAP := [0.095, 0.085]

var bones := [[], []]
## Кольцо в покое: [пояс, середина, край][столбик], по модели.
var rest := []
var hips := -1
## Короткая туника: поднятое бедро несёт край на себе (ступени, бег, присед), а не протыкает его.
var short := false

var _p := [PackedVector3Array(), PackedVector3Array()]
var _v := [PackedVector3Array(), PackedVector3Array()]
var _live := false
var _out := PackedVector3Array()

static var _built := {}


# ─── Сборка ──────────────────────────────────────────────────────────────────

func setup(skel: Skeleton3D, mi: MeshInstance3D, model: String) -> void:
	hips = skel.find_bone("Hips")
	if not _built.has(model):
		_built[model] = _reweight(skel, mi, model)
	rest = _built[model][1]
	short = LEG_TUBES.has(model)
	var skin := mi.skin.duplicate() as Skin
	var hips_inv := skel.get_bone_global_rest(hips).affine_inverse()
	bones = [[], []]
	for c in COLUMNS:
		for row in 2:
			var b := skel.get_bone_count()
			skel.add_bone("Robe%d_%d" % [row, c])
			skel.set_bone_parent(b, hips)
			skel.set_bone_rest(b, hips_inv * Transform3D(Basis(), rest[row][c]))
			skel.reset_bone_pose(b)
			bones[row].append(b)
			skin.add_named_bind("Robe%d_%d" % [row, c], Transform3D(Basis(), -rest[row][c]))
	mi.mesh = _built[model][0]
	mi.skin = skin
	_out.resize(COLUMNS)
	for c in COLUMNS:
		var a := TAU * c / COLUMNS
		_out[c] = Vector3(sin(a), 0.0, cos(a))


static func _reweight(skel: Skeleton3D, mi: MeshInstance3D, model: String) -> Array:
	var rows: Array = ROWS[model]
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	@warning_ignore("integer_division")
	var per := bi.size() / v.size()
	var bind := {}
	var kind := {}
	for b in mi.skin.get_bind_count():
		var n := String(mi.skin.get_bind_name(b))
		if n == "":
			n = skel.get_bone_name(mi.skin.get_bind_bone(b))
		bind[n] = b
		kind[b] = 2 if n.contains("Hand") or n.contains("Index") else (1 if n.contains("Arm") else 0)
	var legs := _leg_tubes(skel, v, idx, LEG_TUBES.get(model, LEG_TUBE))
	# Кольцо: в каждом направлении — где на этой высоте проходит ткань
	var ring := [[], [], []]
	for row in 3:
		for c in COLUMNS:
			var a := TAU * c / COLUMNS
			var dir := Vector3(sin(a), 0.0, cos(a))
			var far := 0.12
			for i in v.size():
				if legs[i] < 0 and absf(v[i].y - rows[row]) < 0.06 and absf(v[i].x) < 0.27:
					var flat := Vector3(v[i].x, 0.0, v[i].z)
					if flat.normalized().dot(dir) > 0.96:
						far = maxf(far, flat.length())
			ring[row].append(dir * far + Vector3.UP * rows[row])
	for i in v.size():
		var o := i * per
		if legs[i] >= 0:
			# Нога в трубке: только свои кости; стопа — как была
			var side := "Left" if legs[i] == 0 else "Right"
			var foot := smoothstep(0.13, 0.05, v[i].y)
			var thigh := smoothstep(0.44, 0.56, v[i].y)
			if v[i].y > 0.1:
				_bind(bi, bw, o, per, {bind[side + "LowerLeg"]: (1.0 - foot) * (1.0 - thigh), bind[side + "Foot"]: foot,
					bind[side + "UpperLeg"]: thigh})
			continue
		if v[i].y > rows[0] + 0.14:
			continue
		var hand := 0.0
		var own := {}
		for k in per:
			var w := bw[o + k]
			if w <= 0.0:
				continue
			var kd: int = kind[bi[o + k]]
			if kd > 0:
				hand += w
			if kd == 2 and absf(v[i].x) < 0.24:
				own[bind["Hips"]] = own.get(bind["Hips"], 0.0) + w
			else:
				own[bi[o + k]] = own.get(bi[o + k], 0.0) + w
		if absf(v[i].x) > 0.24 and hand > 0.3:
			continue
		var cloth := smoothstep(rows[0] + 0.14, rows[0] - 0.06, v[i].y)
		var ang := fposmod(atan2(v[i].x, v[i].z), TAU) / TAU * COLUMNS
		var c0 := int(ang) % COLUMNS
		var low := smoothstep(rows[1] + 0.1, rows[1] - 0.1, v[i].y)
		var base: int = mi.skin.get_bind_count()
		var w := {}
		for b: int in own:
			w[b] = own[b] * (1.0 - cloth)
		for e: Array in [[c0, 1.0 - fposmod(ang, 1.0)], [(c0 + 1) % COLUMNS, fposmod(ang, 1.0)]]:
			w[base + e[0] * 2] = e[1] * cloth * (1.0 - low)
			w[base + e[0] * 2 + 1] = e[1] * cloth * low
		_bind(bi, bw, o, per, w)
	arr[Mesh.ARRAY_BONES] = bi
	arr[Mesh.ARRAY_WEIGHTS] = bw
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	m.surface_set_material(0, mi.mesh.surface_get_material(0))
	return [m, ring]


static func _bind(bi: PackedInt32Array, bw: PackedFloat32Array, o: int, per: int, w: Dictionary) -> void:
	var keys := w.keys()
	keys.sort_custom(func(a: int, b: int) -> bool: return w[a] > w[b])
	var total := 0.0
	for k in mini(per, keys.size()):
		total += w[keys[k]]
	for k in per:
		var on := k < keys.size() and total > 0.0
		bi[o + k] = keys[k] if on else 0
		bw[o + k] = w[keys[k]] / total if on else 0.0


## Вершины ног: от ступней вверх по рёбрам, пока рядом с осью ноги. −1 — не нога, 0 — левая, 1 — правая.
static func _leg_tubes(skel: Skeleton3D, v: PackedVector3Array, idx: PackedInt32Array, tube: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(v.size())
	out.fill(-1)
	var top: float = tube[0]
	var ids := {}
	var weld := PackedInt32Array()
	weld.resize(v.size())
	for i in v.size():
		var key := Vector3i((v[i] * 5000.0).round())
		if not ids.has(key):
			ids[key] = i
		weld[i] = ids[key]
	var near := {}
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := weld[idx[t + e]]
			var b := weld[idx[t + (e + 1) % 3]]
			if v[a].y < top and v[b].y < top:
				if not near.has(a):
					near[a] = []
				if not near.has(b):
					near[b] = []
				near[a].append(b)
				near[b].append(a)
	for side in 2:
		var chain: Array = ClipSteps.LEGS[side]
		var hip := skel.get_bone_global_rest(skel.find_bone(chain[0])).origin
		var knee := skel.get_bone_global_rest(skel.find_bone(chain[1])).origin
		var foot := skel.get_bone_global_rest(skel.find_bone(chain[2])).origin
		var queue: Array[int] = []
		for a: int in near:
			if v[a].y < 0.1 and v[a].x * foot.x > 0.0:
				out[a] = side
				queue.append(a)
		while not queue.is_empty():
			var a: int = queue.pop_back()
			for b: int in near[a]:
				if out[b] >= 0:
					continue
				var y := v[b].y
				var axis := foot.lerp(knee, clampf((y - foot.y) / (knee.y - foot.y), 0.0, 1.0)) if y < knee.y \
					else knee.lerp(hip, (y - knee.y) / (hip.y - knee.y))
				if y < 0.13 or Vector2(v[b].x - axis.x, v[b].z - axis.z).length() < tube[1]:
					out[b] = side
					queue.append(b)
	for i in v.size():
		out[i] = out[weld[i]]
	return out


# ─── Кадр ────────────────────────────────────────────────────────────────────

func reset() -> void:
	_live = false


## to_world — модель → мир; travel — скорость тела (мир); hip — таз (по модели); legs — [бедро, колено, щиколотка, носок] левой и правой (по модели);
## turn — повороты бедра и голени от позы покоя [[бедро, голень], [бедро, голень]]; follow 0…1 — ткань просто лежит
## на ногах (на коленях); simple — без качания (далеко). Возвращает положения костей по модели [ряд][столбик].
func update(dt: float, to_world: Transform3D, travel: Vector3, hip: Transform3D, legs: Array, turn: Array, follow: float, floor_y: float,
		simple: bool) -> Array:
	var inv := to_world.affine_inverse()
	var out := [[], []]
	var anchor := PackedVector3Array()
	var goal := [PackedVector3Array(), PackedVector3Array()]
	var lap := PackedFloat32Array()
	lap.resize(COLUMNS)
	if short:
		var up := [0.0, 0.0]
		for f in 2:
			var d: Vector3 = ((legs[f][1] as Vector3) - (legs[f][0] as Vector3)).normalized()
			up[f] = smoothstep(0.35, 0.8, atan2((hip.basis.orthonormalized().inverse() * d).z, -d.y))
		for c in COLUMNS:
			var l := smoothstep(-0.05, 0.05, rest[1][c].x)
			lap[c] = lerpf(up[1], up[0], l) * smoothstep(-0.05, 0.1, _out[c].z)
	for c in COLUMNS:
		var a: Vector3 = hip * rest[0][c]
		anchor.append(a)
		# Слева или справа: какая нога под этим столбиком
		var left := smoothstep(-0.09, 0.09, rest[1][c].x)
		for row in 2:
			var r: Vector3 = rest[row + 1][c]
			var drop: Vector3 = r - rest[0][c]
			var hang := a + Vector3(hip.basis.x.x * drop.x + hip.basis.z.x * drop.z, drop.y, hip.basis.x.z * drop.x + hip.basis.z.z * drop.z)
			var on_leg: Vector3 = (turn[1][row] * r).lerp(turn[0][row] * r, left)
			on_leg += (turn[1][0].basis * _out[c]).lerp(turn[0][0].basis * _out[c], left) * 0.03 * lap[c]
			goal[row].append(hang.lerp(on_leg, lerpf(0.22, 1.0, maxf(follow, lap[c]))))
	if not _live or simple:
		_live = not simple
		for row in 2:
			_p[row] = to_world * (goal[row] as PackedVector3Array)
			var still := PackedVector3Array()
			still.resize(COLUMNS)
			_v[row] = still
	else:
		for row in 2:
			var om: float = lerpf(OMEGA[row], 22.0, follow)
			var ze: float = lerpf(DAMP[row], 1.0, follow)
			var pp: PackedVector3Array = _p[row]
			var vv: PackedVector3Array = _v[row]
			var gg: PackedVector3Array = to_world * (goal[row] as PackedVector3Array)
			var carry: Vector3 = travel * (1.0 - DRAG[row])
			var den := 1.0 + 2.0 * ze * om * dt + om * om * dt * dt
			for c in COLUMNS:
				if pp[c].distance_squared_to(gg[c]) > 0.36:
					pp[c] = gg[c]
					vv[c] = Vector3.ZERO
				vv[c] = (vv[c] + (gg[c] - pp[c]) * (om * om * dt) + carry * (2.0 * ze * om * dt)) / den
				pp[c] += vv[c] * dt
			_p[row] = pp
			_v[row] = vv
	var local := [inv * (_p[0] as PackedVector3Array), inv * (_p[1] as PackedVector3Array)]
	if follow < 0.99 and not simple:
		var mid := Vector3.ZERO
		for a in anchor:
			mid += a / COLUMNS
		_keep_off_legs(hip, mid, legs, local, 1.0 - follow, lap)
	# Длина звеньев и пол
	for c in COLUMNS:
		var l1: float = rest[0][c].distance_to(rest[1][c])
		var l2: float = rest[1][c].distance_to(rest[2][c])
		var p1: Vector3 = anchor[c] + (local[0][c] - anchor[c]).normalized() * l1
		var p2: Vector3 = local[1][c]
		p2.y = maxf(p2.y, floor_y + 0.03)
		var d := p2 - p1
		p2 = p1 + d.normalized() * clampf(d.length(), l2 * 0.8, l2 * 1.05)
		local[0][c] = p1
		local[1][c] = p2
		out[0].append(_bone(hip.basis, rest[1][c] - rest[0][c], p1 - anchor[c], anchor[c]))
		out[1].append(_bone(hip.basis, rest[2][c] - rest[1][c], p2 - p1, p1))
	if not simple:
		for row in 2:
			_p[row] = to_world * (local[row] as PackedVector3Array)
	return out


## Ноги выталкивают ткань наружу: каждая точка столбика — не ближе к середине, чем нога на этой высоте.
func _keep_off_legs(hip: Transform3D, mid: Vector3, legs: Array, local: Array, k: float, lap: PackedFloat32Array) -> void:
	var turn := Basis(Vector3.UP, atan2(hip.basis.z.x, hip.basis.z.z))
	for row in 2:
		var pts: PackedVector3Array = local[row]
		var push := PackedFloat32Array()
		push.resize(COLUMNS)
		for c in COLUMNS:
			var n := turn * _out[c]
			var side := Vector3(n.z, 0.0, -n.x)
			var p := pts[c]
			var need := 0.0
			for leg: PackedVector3Array in legs:
				for s in 3:
					for t: float in [0.25, 0.65, 1.0]:
						var q := leg[s].lerp(leg[s + 1], t)
						var dy := absf(q.y - p.y)
						if dy > 0.2:
							continue
						var off := (q - p).dot(side)
						# Нога рядом с точкой или, если вынесена далеко, в секторе столбика
						var far := Vector2((q - mid).dot(n), (q - mid).dot(side))
						var sector := (1.0 - smoothstep(0.4, 0.95, absf(far.angle()))) * smoothstep(0.12, 0.3, far.length())
						var fade := (1.0 - smoothstep(0.1, 0.2, dy)) * maxf(1.0 - smoothstep(0.07, 0.17, absf(off)), sector)
						need = maxf(need, ((q - p).dot(n) + LEG_GAP[row]) * fade)
			push[c] = need * k * (1.0 - lap[c])
		for c in COLUMNS:
			# Соседние столбики тянутся следом: ткань — одно полотно
			var around := (push[c - 1] + push[(c + 1) % COLUMNS]) * 0.32
			pts[c] += turn * _out[c] * maxf(push[c], around)
		local[row] = pts


static func _bone(base: Basis, from: Vector3, to: Vector3, at: Vector3) -> Transform3D:
	var b := base.orthonormalized()
	var a := (b * from).normalized()
	var t := to.normalized()
	if a.dot(t) < -0.99:
		return Transform3D(b, at)
	return Transform3D(Basis(Quaternion(a, t)) * b, at)
