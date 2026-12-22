class_name AngelRig
extends Node3D
## Тело ангела: скелеты моделей, пружины и шум — ни одного записанного клипа (CLAUDE.md §4). Поведение, глаз, свет и
## звук — scripts/angel.gd; он зовёт update() каждый кадр. Кости и веса — tools/models/rig_angel.py.
##
## Большое крыло — пять костей: плечо, локоть, кисть, два звена «пальцев». Поза — таблица POSES (град), между позами
## ведут пружины, поверх — взмах: одна и та же волна идёт от плеча к концам с запаздыванием (LAG).
## Малые крылья — корень (поворот узла) и середина: накрывают диск изгибом. Хвост — цепочка точек в мире:
## длина звеньев держится, пол и стены не пускают. Диск, глаз и малые крылья — на «голове»: она смотрит на героя.
## flow — ход времени тела: 0 — всё замерло (заметил героя; глаз вот-вот откроется).

## Мах вниз начался так, что самое быстрое его место будет через lead секунд (звук бьёт вместе с крылом).
signal beat(wing: int, chasing: bool)
## Малые крылья: сдвинулось одно (0…3) / все сомкнулись.
signal lid_moved(i: int)
signal lids_shut
## Крыло дёрнулось.
signal twitched(wing: int)

const FEATHER := preload("res://shaders/angel_feather.gdshader")
## Слой отрисовки ангела: его собственный свет без теней — только на него.
const RENDER_LAYER := 12
## Сетка упрощения модели для тени, м.
const SHADOW_GRID := 0.085

## Поза с открытым глазом — docs/angel/assembly.json: столбцы Basis и корень (левые; правые — зеркало по X).
const OPEN_BIG := Transform3D(Vector3(0.6082, 0.2736, -0.4419), Vector3(-0.2214, 0.7518, 0.1608),
	Vector3(0.4702, 0.0, 0.6472), Vector3(-0.2, 0.08, -0.12))
const OPEN_UPPER := Transform3D(Vector3(0.7794, -0.45, 0.0), Vector3(-0.45, -0.7794, 0.0),
	Vector3(0.0, 0.0, 0.9), Vector3(-0.16, 0.36, -0.05))
const OPEN_LOWER := Transform3D(Vector3(-0.9633, 0.1736, -0.2048), Vector3(0.1699, 0.9848, 0.0361),
	Vector3(-0.2079, 0.0, 0.9781), Vector3(-0.74, -0.5, 0.36))
## Закрытый глаз: те же корни, крылья накрывают диск (посчитано по вершинам вместе с изгибом
## LID_BEND: закрыто 99 % диска, в чашу не входят).
const CLOSED_UPPER := Basis(Vector3(-0.1989, 0.4328, -0.7636), Vector3(-0.714, -0.5352, -0.1173),
	Vector3(0.5106, -0.5799, -0.4617))
const CLOSED_LOWER := Basis(Vector3(-0.626, -0.7565, -0.1891), Vector3(-0.7542, 0.649, -0.0997),
	Vector3(-0.1981, -0.08, 0.9768))
const BIG_SCALE := 0.8

const BONES := 5
## Кости: плечо, локоть, кисть, пальцы 1, пальцы 2. Каждая — Vector3(вокруг X, Y, Z), град, левое крыло:
## Y + — вперёд, вокруг героя; Z − — вверх; X − — висячие перья вперёд. open — посадка из сборки, сгибов нет.
const POSES := {
	"drift": [Vector3(6, 44, -4), Vector3(0, 10, 6), Vector3(0, 8, 4), Vector3(4, 0, 4), Vector3(4, 0, 4)],
	"chase": [Vector3(4, -14, 16), Vector3(0, 60, 6), Vector3(0, 26, 4), Vector3(-26, 0, -6), Vector3(-18, 0, -8)],
	"brace": [Vector3(0, 0, -8), Vector3(0, -6, -4), Vector3(0, -12, -6), Vector3(-10, 0, -22), Vector3(-6, 0, -18)],
	"throw": [Vector3(-4, 37, -25), Vector3(-1, 46, -10), Vector3(3, -37, 20), Vector3(-40, -10, -45), Vector3(-12, 10, 19)],
	"close": [Vector3(-8, 12, -25), Vector3(-8, 35, -20), Vector3(-8, 31, 20), Vector3(-7, -10, 14), Vector3(-38, -10, -4)],
}
## Размах взмаха по костям, град: дрейф — широко и тяжело, погоня — коротко, от плеча.
const FLAP_DRIFT := [Vector3(0, 7, -17), Vector3(0, 6, -11), Vector3(0, 7, -13), Vector3(8, 0, -9), Vector3(10, 0, -11)]
const FLAP_CHASE := [Vector3(0, 9, -16), Vector3(0, -12, -9), Vector3(0, -9, -9), Vector3(9, 0, -8), Vector3(10, 0, -9)]
## На какую долю взмаха кость отстаёт от плеча.
const LAG := [0.0, 0.07, 0.14, 0.21, 0.28]
## Доля взмаха, которую занимает мах вниз: вниз — резко, вверх — медленно.
const DOWN := 0.38
## Изгиб середины малого крыла, град: накрыло диск / раскрыто (ровно посадка из сборки).
const LID_BEND := [[25.0, 0.0], [-25.0, 0.0]]
## Когда раскрывается каждое малое крыло — доля предупреждения: верхние, потом нижние.
const LID_AT := [0.10, 0.26, 0.46, 0.62]
const TAIL := [Vector3(0.0, -0.50, -0.05), Vector3(0.0, -0.82, -0.13), Vector3(0.0, -1.14, -0.21),
	Vector3(0.0, -1.45, -0.26), Vector3(0.0, -1.76, -0.27), Vector3(0.0, -2.05, -0.24), Vector3(0.0, -2.34, -0.18)]
## Насколько звено хвоста тянет к своему месту (1/с²): у тела крепко, к концу почти свободно.
const TAIL_PULL := [0.0, 170.0, 90.0, 46.0, 24.0, 13.0, 8.0]
const TAIL_FLOOR := 0.05

var angel: Angel
var head: Node3D
var eye_node: Node3D
var materials: Array[ShaderMaterial] = []
var flow := 1.0
var chase_w := 0.0

var _body: Skeleton3D
var _wing: Array[Skeleton3D] = []
var _wing_mat := [[], []]
var _lid: Array[Skeleton3D] = []
var _lid_mat: Array[ShaderMaterial] = []

var _pose := [[], []]
var _pose_v := [[], []]
var _phase := [0.0, 0.43]
var _rate := [0.0, 0.0]
var _fired := [false, false]
var _amp := 1.0
var _time := 0.0
var _breath := 0.0
var _spread := 1.0
var _open := 0.0
var _twitch_t := 6.0
var _twitch_wing := -1
var _twitch_hold := 0.0
var _twitch_off: Array = []
var _soft := [1.0, 1.0]
var _brace := [0.0, 0.0]
var _k := [0.0, 0.0, 0.0, 0.0]
var _kv := [0.0, 0.0, 0.0, 0.0]
var _lid_up := [false, false, false, false]
var _shut := true
var _look := Vector2.ZERO
var _look_v := Vector2.ZERO
var _hover := 2.2
var _hover_v := 0.0
var _lean := 0.0
var _lean_v := 0.0
var _tail: PackedVector3Array = []
var _tail_was: PackedVector3Array = []

static var _shadow_cache: ArrayMesh
static var _shadow_shader_cache: Shader


# ─── Сборка ──────────────────────────────────────────────────────────────────

func build(owner_angel: Angel) -> void:
	angel = owner_angel
	name = "Rig"
	_hover = angel.hover_drift
	var bm := _feather("angel_body", 1.9)
	bm.set_shader_parameter("is_tail", true)
	_body = _part("angel_body", bm)
	add_child(_body)
	head = Node3D.new()
	head.name = "Head"
	add_child(head)
	eye_node = Node3D.new()
	eye_node.name = "Eye"
	head.add_child(eye_node)
	for side in 2:
		var mirror := _side(self, side)
		var mat := _feather("angel_wing_big", 2.4)
		var wing := _part("angel_wing_big", mat)
		wing.transform = Transform3D(Basis.from_scale(Vector3.ONE * BIG_SCALE), OPEN_BIG.origin)
		# Тень больших крыльев — от огрублённой копии модели: шесть граней кубической тени × 20 000 — дорого
		var dark := ShaderMaterial.new()
		dark.shader = _shadow_shader()
		materials.append(dark)
		var src := wing.get_child(0) as MeshInstance3D
		var shadow := src.duplicate() as MeshInstance3D
		shadow.name = "Shadow"
		shadow.material_override = dark
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.mesh = _shadow_mesh(src.mesh)
		wing.add_child(shadow)
		mirror.add_child(wing)
		_wing.append(wing)
		_wing_mat[side] = [mat, dark]
		for b in BONES:
			(_pose[side] as Array).append(POSES.drift[b])
			(_pose_v[side] as Array).append(Vector3.ZERO)
	# Порядок раскрытия: верхнее левое, верхнее правое, нижние
	for i in 4:
		var mat := _feather("angel_wing_small", 1.7)
		_lid_mat.append(mat)
		var lid := _part("angel_wing_small", mat)
		_side(head, i % 2).add_child(lid)
		_lid.append(lid)
	_twitch_t = randf_range(5.0, 12.0)


func _side(parent: Node3D, side: int) -> Node3D:
	var n := parent.get_node_or_null("Left" if side == 0 else "Right") as Node3D
	if n == null:
		n = Node3D.new()
		n.name = "Left" if side == 0 else "Right"
		if side == 1:
			n.scale = Vector3(-1.0, 1.0, 1.0)
		parent.add_child(n)
	return n


func _feather(model: String, gain: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FEATHER
	m.set_shader_parameter("albedo_texture", load("res://models/%s_Image_0.jpg" % model))
	m.set_shader_parameter("gain", gain)
	materials.append(m)
	return m


func _part(model: String, mat: Material) -> Skeleton3D:
	var scene: Node = (load("res://models/%s.glb" % model) as PackedScene).instantiate()
	var skel := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skel.get_parent().remove_child(skel)
	skel.owner = null
	scene.free()
	skel.transform = Transform3D.IDENTITY
	skel.name = model
	var mi := skel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	mi.owner = null
	mi.material_override = mat
	mi.layers = 1 << (RENDER_LAYER - 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Без LOD: при 320×240 движок сам упростил бы перья до треугольников
	mi.lod_bias = 128.0
	mi.custom_aabb = mi.mesh.get_aabb().grow(1.8)
	return skel


## Тот же шейдер перьев, но двусторонний: в огрублённой копии часть граней смотрит не туда.
static func _shadow_shader() -> Shader:
	if _shadow_shader_cache == null:
		_shadow_shader_cache = Shader.new()
		_shadow_shader_cache.code = FEATHER.code.replace("render_mode ", "render_mode cull_disabled, ")
	return _shadow_shader_cache


## Для тени: вершины сведены к сетке SHADOW_GRID, схлопнувшиеся и повторные треугольники выброшены. Силуэт тот же.
static func _shadow_mesh(src: Mesh) -> Mesh:
	if _shadow_cache:
		return _shadow_cache
	var arrays := src.surface_get_arrays(0)
	var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var per := bones.size() / from.size()
	var cells := {}
	var points := PackedVector3Array()
	var out_bones := PackedInt32Array()
	var out_weights := PackedFloat32Array()
	var remap := PackedInt32Array()
	remap.resize(from.size())
	for i in from.size():
		var cell := Vector3i((from[i] / SHADOW_GRID).round())
		if not cells.has(cell):
			cells[cell] = points.size()
			points.append(from[i])
			out_bones.append_array(bones.slice(i * per, i * per + 4))
			out_weights.append_array(weights.slice(i * per, i * per + 4))
		remap[i] = cells[cell]
	var seen := {}
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var a := remap[index[t]]
		var b := remap[index[t + 1]]
		var c := remap[index[t + 2]]
		if a == b or b == c or a == c:
			continue
		var lo := mini(a, mini(b, c))
		var hi := maxi(a, maxi(b, c))
		var key := Vector3i(lo, a + b + c - lo - hi, hi)
		if seen.has(key):
			continue
		seen[key] = true
		out.append_array([a, b, c])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var mesh: Array = []
	mesh.resize(Mesh.ARRAY_MAX)
	mesh[Mesh.ARRAY_VERTEX] = points
	mesh[Mesh.ARRAY_NORMAL] = normals
	mesh[Mesh.ARRAY_INDEX] = out
	mesh[Mesh.ARRAY_BONES] = out_bones
	mesh[Mesh.ARRAY_WEIGHTS] = out_weights
	_shadow_cache = ArrayMesh.new()
	_shadow_cache.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh)
	return _shadow_cache


# ─── Пружины ─────────────────────────────────────────────────────────────────

## Шаг пружины (неявный — не разгоняется при любом delta): [где, скорость]. Доходит примерно за 4 / omega с.
static func _spring(x: Variant, v: Variant, to: Variant, omega: float, zeta: float, dt: float) -> Array:
	var w := omega * omega * dt
	v = (v + (to - x) * w) / (1.0 + 2.0 * zeta * omega * dt + w * dt)
	return [x + v * dt, v]


## Взмах: +1 — крыло вверху, −1 — внизу; вниз — за DOWN взмаха, вверх — за остальное.
static func _wave(phase: float) -> float:
	var p := fposmod(phase, 1.0)
	return cos(PI * p / DOWN) if p < DOWN else -cos(PI * (p - DOWN) / (1.0 - DOWN))


## Толчок скорости в такт взмахам (среднее — 1): быстрее всего сразу после маха вниз.
func pulse() -> float:
	return 1.0 + angel.chase_pulse * cos(TAU * (_phase[0] - DOWN - 0.06)) * flow * chase_w


## Забыть всё: ангела переставили.
func reset() -> void:
	_tail.clear()
	_twitch_wing = -1
	_twitch_hold = 0.0
	_look = Vector2.ZERO
	_look_v = Vector2.ZERO
	_brace = [0.0, 0.0]


# ─── Кадр ────────────────────────────────────────────────────────────────────

func update(delta: float) -> void:
	delta = minf(delta, 0.1)
	var chasing := angel.mode == Angel.Mode.CHASE and not angel.frozen()
	var taken := angel.mode == Angel.Mode.TAKEN
	# Глаз вот-вот откроется — взмахи обрываются разом; заметил — замирает всё
	var still := angel.eye != Angel.Eye.CLOSED or angel.frozen() or taken
	flow = move_toward(flow, 0.0 if still else 1.0, delta / (0.05 if still else 0.5))
	_time += delta * flow
	_breath = sin(_time * TAU / 5.2)
	if not angel.frozen():
		chase_w = move_toward(chase_w, 1.0 if chasing else 0.0, delta / 0.45)
		_update_root(delta, chasing, taken)
		_update_phases(delta, chasing)
		_update_twitch(delta, chasing, still)
		_update_wings(delta, chasing)
	_update_head(delta)
	_update_lids(delta)
	_update_tail(delta)
	for m in materials:
		m.set_shader_parameter("sway_time", _time)


func _update_root(delta: float, chasing: bool, taken: bool) -> void:
	var up := angel.hover_drift
	var lean := 1.5 * _breath
	if taken:
		up = angel.hover_grab
		lean = 9.0
	elif chasing:
		up = angel.hover_chase
		lean = angel.chase_lean
	var s := _spring(_hover, _hover_v, up, 7.0, 0.9, delta)
	_hover = s[0]
	_hover_v = s[1]
	s = _spring(_lean, _lean_v, lean, 8.0, 0.85, delta)
	_lean = s[0]
	_lean_v = s[1]
	# Дрейф: вдох; погоня: тело подбрасывает каждый мах
	var bob := _breath * 0.05 * (1.0 - chase_w) - _wave(_phase[0] - 0.12) * 0.055 * chase_w * _amp
	position = Vector3(0.0, _hover + bob, 0.0)
	basis = Basis(Vector3.UP, angel.heading()) * Basis(Vector3.RIGHT, deg_to_rad(_lean)) * Basis(Vector3.BACK, angel.bank())


func _update_phases(delta: float, chasing: bool) -> void:
	for i in 2:
		var period: float = angel.beat_chase if chasing else angel.beat_drift * (1.0 if i == 0 else 1.13)
		var rate := 1.0 / maxf(period, 0.1)
		# В погоне крылья бьют почти вместе, в дрейфе — каждое в свой такт
		if chasing and i == 1:
			rate += clampf(wrapf(_phase[0] - 0.05 - _phase[1], -0.5, 0.5) * 3.0, -0.6 * rate, 1.2 * rate)
		var free := 0.0 if i == _twitch_wing and _twitch_hold > 0.0 else 1.0
		_rate[i] = lerpf(_rate[i], rate * free, 1.0 - exp(-(30.0 if free < 0.5 else 5.0) * delta))
		_phase[i] = fposmod(_phase[i] + _rate[i] * flow * delta, 1.0)
		# Звук: до самого быстрого места маха осталось столько, сколько звук набирает силу
		var left := fposmod(DOWN * 0.5 - _phase[i], 1.0) / maxf(_rate[i], 0.01)
		if left > 0.5 * period:
			_fired[i] = false
		elif not _fired[i] and left <= angel.beat_lead(chasing) and flow > 0.9 and free > 0.5:
			_fired[i] = true
			beat.emit(i, chasing)


## Раз в 5–12 с одно крыло рывком сбивается и замирает; остальное плывёт как плыло.
func _update_twitch(delta: float, chasing: bool, still: bool) -> void:
	if _twitch_wing >= 0:
		_twitch_hold -= delta
		if _twitch_hold <= -0.6 or still or chasing:
			_twitch_wing = -1
			_twitch_hold = 0.0
		return
	if still or chasing:
		return
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		twitch(randi() % 2)


func twitch(wing: int) -> void:
	_twitch_t = randf_range(angel.twitch_min, angel.twitch_max)
	_twitch_wing = wing
	_twitch_hold = randf_range(0.45, 0.8)
	var s := -1.0 if randf() < 0.5 else 1.0
	_twitch_off = [Vector3(0.0, 10.0 * s, -14.0), Vector3(0.0, 24.0 * s, randf_range(-10.0, 10.0)),
		Vector3(0.0, 20.0 * s, 12.0 * s), Vector3(-14.0, 0.0, -20.0), Vector3(-10.0, 0.0, -16.0)]
	twitched.emit(wing)


func _pose_of(i: int, chasing: bool) -> Array:
	var out: Array = (POSES.chase if chasing else POSES.drift).duplicate()
	if angel.mode == Angel.Mode.TAKEN:
		return POSES.close
	if angel.lunging:
		return POSES["throw"]
	# Открытый глаз — ровно посадка из сборки; в погоне крылья остаются сложенными, иначе в 3 м не пройти
	if angel.eye == Angel.Eye.OPEN or (angel.mode == Angel.Mode.HOLD and angel.openness > 0.9):
		var k := 0.3 if chasing else 1.0
		var e := _open_euler()
		out[0] = (out[0] as Vector3).lerp(e, k)
		for b in range(1, BONES):
			out[b] = (out[b] as Vector3) * (1.0 - k)
		return out
	# Поворот в погоне: внешнее крыло распрямляется и упирается в стену
	var br: float = _brace[i]
	if br > 0.001:
		var reach: float = clampf((angel.wall_gap(i) - 0.25) / 1.75, 0.15, 1.0)
		for b in BONES:
			var to: Vector3 = POSES.brace[b]
			if b == 0:
				to.y += rad_to_deg(acos(reach))
			out[b] = (out[b] as Vector3).lerp(to, br)
	return out


static func _open_euler() -> Vector3:
	return OPEN_BIG.basis.orthonormalized().get_euler(EULER_ORDER_YXZ) * (180.0 / PI)


func _update_wings(delta: float, chasing: bool) -> void:
	var opened := angel.openness > 0.9 or angel.mode == Angel.Mode.TAKEN or angel.lunging
	_amp = move_toward(_amp, 0.0 if opened else 1.0, delta / 0.35)
	var grasp := angel.lunging or angel.mode == Angel.Mode.TAKEN
	var turn := angel.turn_speed()
	for i in 2:
		var outer := turn > 0.0 if i == 0 else turn < 0.0
		var want := smoothstep(0.7, 1.7, absf(turn)) if chasing and outer and angel.wall_gap(i) < 2.4 else 0.0
		_brace[i] = move_toward(_brace[i], want, delta / (0.16 if want > _brace[i] else 0.45))
		var pose := _pose_of(i, chasing)
		var jerk := i == _twitch_wing and _twitch_hold > 0.0
		# Жёсткость: рывок и бросок — мгновенно, обычные переходы — 0,3–0,6 с
		var to_soft := 48.0 if jerk else (24.0 if angel.lunging else (15.0 if grasp else 9.0))
		_soft[i] = to_soft if to_soft > _soft[i] else lerpf(_soft[i], to_soft, 1.0 - exp(-8.0 * delta))
		var wing := _wing[i]
		var parent := Basis.IDENTITY
		for b in BONES:
			var to: Vector3 = pose[b]
			if jerk:
				to += _twitch_off[b]
			# Концы отстают от плеча и при смене позы
			var omega: float = _soft[i] * (1.0 - 0.09 * b)
			var s := _spring(_pose[i][b], _pose_v[i][b], to, omega, 0.8, delta)
			_pose[i][b] = s[0]
			_pose_v[i][b] = s[1]
			var w := _wave(_phase[i] - LAG[b])
			var flap: Vector3 = (FLAP_DRIFT[b] as Vector3).lerp(FLAP_CHASE[b], chase_w) * w
			var calm := 1.0 - 0.75 * float(_brace[i])
			var e: Vector3 = _pose[i][b] + flap * _amp * calm
			if b == 0:
				e.z -= 2.5 * _breath * (1.0 - chase_w) * _amp
			var rot := Basis.from_euler(e * (PI / 180.0), EULER_ORDER_YXZ)
			parent = parent * rot
			wing.set_bone_pose_rotation(b, rot.get_rotation_quaternion())
			if b == 0:
				# Поворот — вокруг корня модели, как в сборке, а не вокруг самой кости
				wing.set_bone_pose_position(0, rot * wing.get_bone_rest(0).origin)
		# «Пальцы» расходятся веером: шире поперёк
		var fan := 1.0
		if angel.lunging:
			fan = 1.75
		elif angel.mode == Angel.Mode.TAKEN:
			fan = 1.35
		elif chasing:
			fan = 1.15
		_spread = lerpf(_spread, fan, 1.0 - exp(-14.0 * delta))
		wing.set_bone_pose_scale(3, Vector3(1.0, 1.0, _spread))
		var plane := angel.wall_plane(i)
		for m: ShaderMaterial in _wing_mat[i]:
			m.set_shader_parameter("sway", 1.0 - 0.85 * smoothstep(0.5, 1.0, angel.openness))
			m.set_shader_parameter("wall_plane", plane)


## Диск, глаз и малые крылья: смотрит на героя, если знает, где он; заметил — рывком.
func _update_head(delta: float) -> void:
	var dir := Vector3(sin(angel.heading()), 0.0, cos(angel.heading()))
	var at := angel.watched()
	if at != Vector3.INF:
		dir = at - (global_position)
	var l := (basis.orthonormalized().inverse() * dir).normalized()
	var want := Vector2(clampf(atan2(l.x, l.z), -1.9, 1.9), clampf(-asin(clampf(l.y, -1.0, 1.0)), -0.75, 0.75))
	var omega := 9.0
	if angel.frozen():
		# Полсекунды неподвижности; диск срывается сразу, одним рывком
		want = want if angel.frozen_for() > 0.12 else _look
		omega = 42.0
	elif angel.mode == Angel.Mode.DRIFT:
		omega = 4.5
	var s := _spring(_look, _look_v, want, omega, 0.75, delta)
	_look = s[0]
	_look_v = s[1]
	head.basis = Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)
	var chest := Vector3.ONE * (1.0 + 0.022 * _breath * (1.0 - chase_w))
	_body.set_bone_pose_rotation(0, head.basis.get_rotation_quaternion())
	_body.set_bone_pose_scale(0, chest)
	# Под «ладонями» диск утоплен в чашу, раскрылись — выходит вперёд, к краю перьев
	eye_node.position.z = lerpf(0.23, 0.36, smoothstep(0.1, 0.7, (_k[0] + _k[1] + _k[2] + _k[3]) * 0.25))


static func _quat(b: Basis, s: float) -> Quaternion:
	b = b * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	return Basis(b.x / s, b.y / s, b.z / s).orthonormalized().get_rotation_quaternion()


## Малые крылья в модели зеркальны: поворот между закрытой и открытой посадкой.
static func _lid_basis(shut: Basis, opened: Basis, k: float, s: float) -> Basis:
	if absf(k - 1.0) < 0.001:
		return opened
	return Basis(_quat(shut, s).slerp(_quat(opened, s), k)) * Basis.from_scale(Vector3(-s, s, s))


## Ладони на глазу: раскрываются по одной, верхние первыми; закрываются все разом, хлопком.
func _update_lids(delta: float) -> void:
	var part := 0.0
	match angel.eye:
		Angel.Eye.WARNING:
			part = angel.warning_part()
		Angel.Eye.OPEN:
			part = 2.0
	if angel.mode == Angel.Mode.TAKEN:
		part = maxf(part, angel.openness * 1.1)
	var all_shut := true
	for i in 4:
		var up: bool = part > LID_AT[i]
		if up and not _lid_up[i]:
			lid_moved.emit(i)
		_lid_up[i] = up
		var to := 0.0
		if up:
			# До самого открытия крылья ещё нависают над краем диска
			to = 1.0 if part > 1.0 else 0.82
		var s := _spring(_k[i], _kv[i], to, 11.0 if up else 30.0, 0.62 if up else 1.0, delta)
		_k[i] = s[0]
		_kv[i] = s[1]
		if not up and _k[i] < 0.02:
			# Хлопок: ладонь упёрлась в край чаши
			_k[i] = 0.0
			_kv[i] = 0.0
		all_shut = all_shut and _k[i] < 0.12
		var top := i < 2
		var from := OPEN_UPPER if top else OPEN_LOWER
		var size := 0.9 if top else 1.0
		var k: float = _k[i]
		var quiver := sin(angel.clock() * 31.0 + i * 1.9) * 0.02 if angel.eye == Angel.Eye.WARNING and up else 0.0
		var breath := sin(_time * 1.1 + i * 0.7) * 0.025 * (1.0 - clampf(k, 0.0, 1.0))
		_lid[i].transform = Transform3D(Basis(Vector3.BACK, breath + quiver)
			* _lid_basis(CLOSED_UPPER if top else CLOSED_LOWER, from.basis, k, size), from.origin)
		# Середина гнётся по диску, а в движении отстаёт от корня
		var bend: Array = LID_BEND[0 if top else 1]
		var mid := lerpf(bend[0], bend[1], clampf(k, 0.0, 1.0)) + clampf(float(_kv[i]) * 7.0, -38.0, 38.0) \
			+ 3.0 * sin(_time * 1.1 + i * 0.7 - 0.8) * (1.0 - clampf(k, 0.0, 1.0))
		_lid[i].set_bone_pose_rotation(1, Quaternion(Vector3.UP, deg_to_rad(mid)))
		_lid_mat[i].set_shader_parameter("sway", 0.5)
	if all_shut and not _shut:
		lids_shut.emit()
	_shut = all_shut


# ─── Хвост ───────────────────────────────────────────────────────────────────

func _update_tail(delta: float) -> void:
	var rest := PackedVector3Array()
	for p: Vector3 in TAIL:
		rest.append(global_transform * p)
	if _tail.size() != TAIL.size() or _tail[0].distance_to(rest[0]) > 1.5:
		_tail = rest.duplicate()
		_tail_was = rest.duplicate()
	var steps := clampi(ceili(delta / 0.0084), 1, 6)
	var dt := delta / steps
	if dt <= 0.0:
		return
	var from := _tail[0]
	var low := angel.floor_y() + TAIL_FLOOR
	for n in steps:
		_tail[0] = from.lerp(rest[0], float(n + 1) / steps)
		for i in range(1, _tail.size()):
			var p := _tail[i]
			var v := ((p - _tail_was[i]) / dt).limit_length(14.0)
			_tail_was[i] = p
			var sway := global_basis.x * sin(_time * 1.3 - i * 0.75) * 0.035 * i
			v += ((rest[i] + sway - p) * TAIL_PULL[i] + Vector3.DOWN * 5.0) * dt
			# На полу трётся о плиты
			v *= exp(-(9.0 if p.y < low + 0.02 else 3.4) * dt)
			_tail[i] = p + v * dt
		for k in 3:
			for i in range(1, _tail.size()):
				var d := _tail[i] - _tail[i - 1]
				var length: float = (TAIL[i] as Vector3).distance_to(TAIL[i - 1])
				_tail[i] = _tail[i - 1] + (d.normalized() if d.length() > 0.001 else Vector3.DOWN) * length
				if _tail[i].y < low:
					# Лёг: остаток длины уходит вбок по полу, а не под него
					var drop := clampf(_tail[i - 1].y - low, -length, length)
					var flat := Vector3(d.x, 0.0, d.z)
					if flat.length() < 0.01:
						flat = -global_basis.z
					flat.y = 0.0
					_tail[i] = _tail[i - 1] + flat.normalized() * sqrt(length * length - drop * drop) + Vector3.DOWN * drop
	_tail_walls()
	# Точки → кости: каждая повёрнута от направления покоя к направлению звена
	var inv := global_basis.orthonormalized().inverse()
	var parent := _body.get_bone_global_pose(0)
	for i in range(1, TAIL.size()):
		var was: Vector3 = (TAIL[i] as Vector3 - TAIL[i - 1]).normalized()
		var now := (inv * (_tail[i] - _tail[i - 1])).normalized()
		# Поворот головы гаснет в первых звеньях, а не скручивает шею
		var twist := Basis(Vector3.UP, _look.x * [0.0, 0.45, 0.15, 0.0, 0.0, 0.0, 0.0][i])
		var pose := Transform3D(Basis(Quaternion(was, now)) * twist, inv * (_tail[i - 1] - global_position))
		var local := parent.affine_inverse() * pose
		_body.set_bone_pose_position(i, local.origin)
		_body.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())
		_body.set_bone_pose_scale(i, local.basis.get_scale())
		parent = pose


func _tail_walls() -> void:
	var space := get_world_3d().direct_space_state
	for i in range(1, _tail.size()):
		var q := PhysicsRayQueryParameters3D.create(_tail[i - 1], _tail[i], NoiseSystem.WALL_MASK, [angel.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.5:
			var n: Vector3 = hit.normal
			_tail[i] += n * (0.08 - (_tail[i] - (hit.position as Vector3)).dot(n))


## Точки хвоста в мире (для тестов).
func tail_points() -> PackedVector3Array:
	return _tail
