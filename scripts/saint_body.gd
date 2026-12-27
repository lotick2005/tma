class_name SaintBody
extends SkeletonModifier3D
## Тело святого поверх мокапа Mixamo (CLAUDE.md §4 «Восставшие святые»). Клип остаётся основой, а этот слой:
##   — ставит ступни на землю и держит их на месте, пока на них вес (по пятке не едут, по ступеням шагают);
##   — ведёт видимое тело за капсулой с весом: разгон и остановка с наклоном, поворот — голова, плечи, потом ноги;
##   — корпус, голова и руки догоняют таз с запаздыванием; переходы между клипами — инерцией, без склеек;
##   — характер состояний (mood): слушает, ищет рукой, гонится с вытянутыми руками, хватает;
##   — подол и покрывало (Robe).
## Поведение (слух, зрение, скорость, путь) этот слой не трогает: капсула идёт, как шла, тело — в пределах LAG_MAX от неё.
## Хозяин (Saint или CutsceneActor) зовёт walk() / stand() и ставит mood, look_at, reach_at.
## Все расчёты — в осях модели (+Z — вперёд, левая сторона — +X), перевод в мир — _frame.

enum Mood { CALM, HEARD, SEARCH, CHASE, GRAB, SCENE }

## Ступня встала на землю (звук шага).
signal stepped(at: Vector3)

## Дальше этого от камеры ткань и лучи под ступни не считаются; дальше FAR — слой выключен (туман закрывает на 13,5 м).
const NEAR := 9.0
const FAR := 15.0
## Насколько видимое тело может отстать от капсулы, м.
const LAG_MAX := 0.26
## Хватает: видимое тело встаёт от шеи героя на длину своей руки (до запястья) и ещё на столько, м.
const GRAB_GAP := 0.34
## Клип сам сутулится — разогнуть: [корпус, голова], град.
const STRAIGHTEN := {"walk_sad": [-7.0, -20.0]}
## Наклон корпуса и головы по состоянию, град: [корпус вперёд, голова вниз].
const POSTURE := {Mood.CALM: [3.0, 9.0], Mood.HEARD: [5.0, 3.0], Mood.SEARCH: [10.0, 0.0], Mood.CHASE: [17.0, -13.0],
	Mood.GRAB: [16.0, -8.0], Mood.SCENE: [0.0, 0.0]}
## Кости, которые догоняют мокап с запаздыванием: [кость, быстрота 1/с].
const LOOSE := [["Chest", 17.0], ["UpperChest", 15.0], ["Neck", 13.0], ["Head", 11.0], ["LeftShoulder", 15.0],
	["RightShoulder", 15.0], ["LeftUpperArm", 11.0], ["RightUpperArm", 11.0], ["LeftLowerArm", 9.0],
	["RightLowerArm", 9.0], ["LeftHand", 9.0], ["RightHand", 9.0]]
const ARMS := [["LeftUpperArm", "LeftLowerArm", "LeftHand"], ["RightUpperArm", "RightLowerArm", "RightHand"]]
## Переход между клипами: половина расхождения уходит за столько секунд (весь — примерно за 0,4).
const BLEND_HALF := 0.075
## Дальше этого от таза ступня вперёд и назад не уходит, в длинах ноги; насколько таз ниже в погоне, в поиске и в хвате.
const STRIDE_MAX := 0.76
const SINK := {Mood.CHASE: 0.075, Mood.GRAB: 0.05, Mood.SEARCH: 0.025, Mood.HEARD: 0.02}
const SLIP_RATE := 15.0
enum Foot { DOWN, SWING, STEP }

var mood := Mood.CALM
## Куда смотреть (мир) и откуда шум; INF — прямо перед собой.
var look_at := Vector3.INF
## Куда тянутся руки (мир, шея героя); INF — просто вперёд.
var reach_at := Vector3.INF
## Свой у каждого: темп, длина шага, ширина шага, наклон головы набок (град).
var tempo := 1.0
var stride := 1.0
var width := 1.0
var tilt := 7.0
## Рывок головы: доля 0…1 и поворот (задаёт Saint).
var jerk := 0.0
var jerk_rot := Vector3.ZERO
## Дополнение хозяина поверх готовой позы (удар камнем первого святого).
var after := Callable()
## Считается ли слой сейчас полностью (рядом с камерой).
var active_near := false
## Для проверки: положение подушечек стоп (мир), состояние, видимое тело.
var ball := [Vector3.ZERO, Vector3.ZERO]
var foot_state := [Foot.DOWN, Foot.DOWN]

var _host: Node3D
var _ch: CharacterModel
var _skel: Skeleton3D
var _robe := Robe.new()
var _model := ""
var _skip: Array[RID] = []
var _k := 1.0

var _n := 0
var _parent := PackedInt32Array()
var _rest_pos := PackedVector3Array()
var _rest_q: Array[Quaternion] = []
var _rest_g: Array[Quaternion] = []
var _rest_at := PackedVector3Array()
var _id := {}
var _q: Array[Quaternion] = []
var _g: Array[Quaternion] = []
var _at := PackedVector3Array()
var _extra := {}

var _clip := ""
var _cuts := -1
var _steps: ClipSteps
var _walking := false
var _want_speed := 0.0
var _hold := 0.0
var _heard_t := 0.0
var _was: Array[Quaternion] = []
var _was2: Array[Quaternion] = []
var _was_dt := 0.016
var _off := PackedVector3Array()
var _off_v := PackedVector3Array()
var _off_on := false
var _hip_was := Vector3.ZERO
var _hip_off := Vector3.ZERO
var _loose := {}

var _ready_now := false
var _pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _cap_was := Vector3.ZERO
var _cap_vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _yaw := 0.0
var _yaw_v := 0.0
var _chest_yaw := 0.0
var _chest_v := 0.0
var _head_yaw := 0.0
var _head_v := 0.0
var _lean := Vector3.ZERO
var _lean_v := Vector3.ZERO
var _head_tip := Vector3.ZERO
var _head_tip_v := Vector3.ZERO
var _swing := Vector3.ZERO
var _swing_v := Vector3.ZERO
var _recoil := 0.0
var _recoil_v := 0.0
var _floor_s := 0.0
var _drop := 0.0
var _drop_v := 0.0
var _frame := Transform3D()
var _time := 0.0
var _seed := 0.0
var _legs_w := 1.0
var _arm_w := [0.0, 0.0]
var _arm_at := [Vector3.ZERO, Vector3.ZERO]
var _arm_v := [Vector3.ZERO, Vector3.ZERO]

# Ступни: где стоит (мир), поворот, сдвиг от клипа (гаснет в полёте), шаг на месте
var _lock := [Vector3.ZERO, Vector3.ZERO]
var _lock_yaw := [0.0, 0.0]
var _slip := [Vector3.ZERO, Vector3.ZERO]
var _slip_yaw := [0.0, 0.0]
var _slip_v := [Vector3.ZERO, Vector3.ZERO]
var _want_was := [Vector3.ZERO, Vector3.ZERO]
var _want_v := [Vector3.ZERO, Vector3.ZERO]
var _air := [0.0, 0.0]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _from_yaw := [0.0, 0.0]
var _ground := [0.0, 0.0]
var _ground_v := [0.0, 0.0]
var _heel := [0.0, 0.0]
var _heel_v := [0.0, 0.0]
var _shown := [0.0, 0.0]
var _soft := [0.0, 0.0]
var _warp := 1.0
var _arm_long := 0.36
var _pole := [Vector3.BACK, Vector3.BACK]
var _step_time := [0.34, 0.34]
## Куда ступня повёрнута сейчас; оторвалась раньше клипа (не доставала) — ждёт следующего шага; сколько ещё лететь, с.
var _turned := [0.0, 0.0]
var _early := [false, false]
var _land := [0.0, 0.0]


## Повесить слой на персонажа host (модель уже собрана). gait — из GAITS, skip — кого лучи под ступни не видят.
static func attach(host: Node3D, ch: CharacterModel, gait := 0, skip: Array[RID] = []) -> SaintBody:
	var b := SaintBody.new()
	b.name = "Body"
	b._host = host
	b._ch = ch
	b._skel = ch.skeleton
	b._model = ch.model
	b._skip = skip
	ch.hard_cut = true
	b._robe.setup(ch.skeleton, ch.mesh_instance, ch.model)
	b._collect()
	b.set_gait(gait)
	ch.skeleton.add_child(b)
	return b


## Походки: [клип шагом, темп, длина шага, ширина, наклон головы набок].
const GAITS := [
	["walk_sad", 1.0, 1.0, 1.0, 9.0],
	["walk_calm", 0.94, 1.0, 0.85, -7.0],
	["walk_sad", 0.86, 1.0, 1.25, -11.0],
	["walk_calm", 1.1, 1.0, 1.1, 6.0],
	["walk_sad", 1.13, 1.0, 0.8, 5.0],
	["walk_calm", 1.02, 1.0, 1.2, -10.0],
]
var stroll := "walk_sad"


func set_gait(i: int) -> void:
	var g: Array = GAITS[posmod(i, GAITS.size())]
	stroll = g[0]
	tempo = g[1]
	stride = g[2]
	width = g[3]
	tilt = g[4]
	_seed = i * 1.73


func _collect() -> void:
	_n = _robe.bones[0][0]
	for b in _n:
		_id[_skel.get_bone_name(b)] = b
		_parent.append(_skel.get_bone_parent(b))
		var r := _skel.get_bone_rest(b)
		_rest_pos.append(r.origin)
		_rest_q.append(r.basis.get_rotation_quaternion())
		var g := _skel.get_bone_global_rest(b)
		_rest_g.append(g.basis.get_rotation_quaternion())
		_rest_at.append(g.origin)
	_arm_long = _rest_pos[_id.LeftLowerArm].length() + _rest_pos[_id.LeftHand].length()
	_q = _rest_q.duplicate()
	_g = _rest_g.duplicate()
	_was = _rest_q.duplicate()
	_was2 = _rest_q.duplicate()
	_at = _rest_at.duplicate()
	_off.resize(_n)
	_off_v.resize(_n)


# ─── Команды хозяина ─────────────────────────────────────────────────────────

## Идти клипом clip со скоростью speed, м/с. Темп клипа и длину шага под скорость подбирает слой.
func walk(clip: String, speed: float) -> void:
	_want_speed = speed
	_hold = 0.0
	if _walking and _ch.current == clip:
		return
	var from := _steps
	var was_walking := _walking
	var t := _ch.anim.current_animation_position if _ch.anim.is_playing() else 0.0
	_walking = true
	_ch.play(clip, 0.0, 0.6)
	var to := ClipSteps.of(_skel, _model, clip)
	if was_walking and from:
		# С походки на походку — в ту же фазу шага
		_ch.anim.seek(fposmod(to.lift_time(0) + (t - from.lift_time(0)) / from.length * to.length, to.length), true)
	else:
		# Первой шагает та нога, что стоит дальше сзади
		var back := 0 if _behind(0) > _behind(1) else 1
		_ch.anim.seek(maxf(to.lift_time(back) - to.length * 0.04, 0.0), true)


## Стоять (клип на месте).
func stand(clip: String, restart := false, speed := 1.0) -> void:
	if _hold > 0.0:
		return
	_walking = false
	_ch.play(clip, 0.0, speed, restart)


## Замер на полушаге: клип останавливается на seconds, нога в воздухе опускается там, где была.
func freeze(seconds: float) -> void:
	_heard_t = 0.0
	_hold = seconds if _walking else 0.0
	_walking = false


## Забыть всё: хозяина переставили.
func reset() -> void:
	_ready_now = false
	_hold = 0.0
	_walking = false
	_robe.reset()


## Голова, как она видна (мир).
func head_point() -> Vector3:
	if not active_near:
		return _skel.global_transform * _skel.get_bone_global_pose(_id.Head).origin
	return _frame * _at[_id.Head]


## Середина между кистями, как их видно (мир).
func grip_point() -> Vector3:
	var out := Vector3.ZERO
	for bn: String in ["LeftHand", "RightHand"]:
		out += 0.5 * (_frame * _at[_id[bn]] if active_near else _skel.global_transform * _skel.get_bone_global_pose(_id[bn]).origin)
	return out


func _behind(f: int) -> float:
	return -(_frame.affine_inverse() * (ball[f] as Vector3)).z


# ─── Пружины ─────────────────────────────────────────────────────────────────

static func _spring(x: Variant, v: Variant, to: Variant, omega: float, zeta: float, dt: float) -> Array:
	var w := omega * omega * dt
	v = (v + (to - x) * w) / (1.0 + 2.0 * zeta * omega * dt + w * dt)
	return [x + v * dt, v]


static func _turn(from: float, to: float) -> float:
	return wrapf(to - from, -PI, PI)


static func _vec(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	var a := q.get_angle()
	return q.get_axis() * a if a > 1e-5 else Vector3.ZERO


static func _quat(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 1e-5 else Quaternion.IDENTITY


# ─── Кадр ────────────────────────────────────────────────────────────────────

func _process_modification_with_delta(delta: float) -> void:
	var cam := _skel.get_viewport().get_camera_3d() if _skel.is_inside_tree() else null
	var d := cam.global_position.distance_to(_skel.global_position) if cam else 0.0
	if d > FAR or not _skel.is_visible_in_tree():
		# Далеко в тумане: чистый мокап, ткань — на ногах
		_ready_now = false
		active_near = false
		_drive_clip(delta, Vector2(_cap_vel.x, _cap_vel.z).length())
		_follow_capsule(delta, true)
		_far_robe()
		if after.is_valid():
			after.call()
		return
	active_near = true
	var full := d < NEAR
	var dt := clampf(delta, 0.0005, 0.05)
	_time += dt
	if _hold > 0.0:
		_hold -= dt
		if _hold <= 0.0 and mood != Mood.HEARD:
			_hold = 0.0
	_heard_t += dt
	_read_clip(dt)
	_follow_capsule(dt, not _ready_now)
	_drive_clip(dt, Vector2(_vel.x, _vel.z).length())
	_legs_w = move_toward(_legs_w, 1.0 if _steps.standing else 0.0, dt / 0.35) if _ready_now else (1.0 if _steps.standing else 0.0)
	_posture(dt)
	_forward(1)
	_reach(dt)
	_feet(dt, full)
	_write()
	_dress(dt, full)
	_ready_now = true
	if after.is_valid():
		after.call()


## Темп клипа ходьбы: быстрее идёт — чаще шаг, но и шаг длиннее (остаток добирает _warp).
func _drive_clip(_dt: float, speed: float) -> void:
	if _hold > 0.0:
		_ch.anim.speed_scale = 0.0
	elif _walking and _steps and _steps.loop_speed > 0.0:
		var pace := speed / _steps.loop_speed
		var beat := clampf(pow(maxf(pace, 0.01), 0.55) * tempo, 0.5, 1.75)
		if mood == Mood.CHASE:
			# Неровно: один шаг длинный, другой короче
			beat *= 0.93 + 0.17 * sin(TAU * _ch.anim.current_animation_position / _steps.length + _seed)
		_ch.anim.speed_scale = beat


## Прочитать позу клипа; клип сменился — расхождение со старой позой гаснет по инерции.
func _read_clip(dt: float) -> void:
	for b in _n:
		_q[b] = _skel.get_bone_pose_rotation(b)
	var hip := _skel.get_bone_pose_position(_id.Hips)
	if _ch.cuts != _cuts or _clip != _ch.current:
		_clip = _ch.current
		_cuts = _ch.cuts
		_steps = ClipSteps.of(_skel, _model, _clip)
		if _ready_now:
			_off_on = true
			for b in _n:
				_off[b] = _vec(_was[b] * _q[b].inverse())
				_off_v[b] = (_vec(_was[b] * _was2[b].inverse()) / _was_dt).limit_length(6.0)
			_hip_off = _hip_was - hip
	if not _ready_now:
		_off_on = false
		_hip_off = Vector3.ZERO
		_floor_s = _clip_floor()
	if _off_on:
		var y := 1.3863 / BLEND_HALF * 0.5
		var e := exp(-y * dt)
		var most := 0.0
		for b in _n:
			var j := _off_v[b] + _off[b] * y
			_off[b] = (_off[b] + j * dt) * e
			_off_v[b] = (_off_v[b] - j * y * dt) * e
			most = maxf(most, _off[b].length_squared())
			_q[b] = _quat(_off[b]) * _q[b]
		_off_on = most > 1e-6
	_hip_off *= exp(-dt / 0.11)
	_floor_s = lerpf(_floor_s, _clip_floor(), 1.0 - exp(-dt / 0.09))
	for b in _n:
		_was2[b] = _was[b]
		_was[b] = _q[b]
	_was_dt = dt
	_hip_was = hip + _hip_off
	_at[_id.Hips] = _hip_was
	# Запаздывание: корпус, голова, руки догоняют мокап
	for e: Array in LOOSE:
		var b: int = _id[e[0]]
		if not _ready_now or not _loose.has(b):
			_loose[b] = [_q[b], Vector3.ZERO]
			continue
		var om: float = e[1] * (1.35 if mood == Mood.CHASE else 1.0)
		var s: Array = _loose[b]
		var err := _vec(_q[b] * (s[0] as Quaternion).inverse())
		var v: Vector3 = (s[1] + err * (om * om * dt)) / (1.0 + 1.3 * om * dt + om * om * dt * dt)
		s[0] = (_quat(v * dt) * (s[0] as Quaternion)).normalized()
		s[1] = v
		_q[b] = s[0]


func _clip_floor() -> float:
	return _steps.floor_at(_ch.anim.current_animation_position)


## Видимое тело идёт за капсулой: ограниченный разгон, поворот таза; куда именно — _frame.
func _follow_capsule(dt: float, snap: bool) -> void:
	var sk := _skel.global_transform
	_k = sk.basis.get_scale().y
	var to := sk.origin
	var yaw := atan2(sk.basis.z.x, sk.basis.z.z)
	var grab := mood == Mood.GRAB and reach_at != Vector3.INF
	if grab:
		# Хватает: подаётся к герою, пока руки не достают
		var away := to - reach_at
		away.y = 0.0
		if away.length() > 0.05:
			var near := reach_at + away.normalized() * (GRAB_GAP + _arm_long)
			to = Vector3(near.x, to.y, near.z)
			yaw = atan2(-away.x, -away.z)
	if snap or _pos.distance_to(to) > 1.4:
		_ready_now = false
		_cap_vel = _cap_vel.lerp((sk.origin - _cap_was) / maxf(dt, 1e-4), 0.2) if snap and sk.origin.distance_to(_cap_was) < 1.0 else Vector3.ZERO
		_cap_was = sk.origin
		_pos = to
		_vel = Vector3.ZERO
		_yaw = yaw
		_yaw_v = 0.0
		_chest_yaw = yaw
		_chest_v = 0.0
		_head_yaw = yaw
		_head_v = 0.0
		_lean = Vector3.ZERO
		_lean_v = Vector3.ZERO
		_swing = Vector3.ZERO
		_swing_v = Vector3.ZERO
		_acc = Vector3.ZERO
		_drop = 0.0
		_drop_v = 0.0
		_frame = Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _k), _pos)
		return
	var raw := (sk.origin - _cap_was) / dt
	_cap_was = sk.origin
	raw.y = 0.0
	_cap_vel = _cap_vel.lerp(raw, 1.0 - exp(-24.0 * dt))
	var err := to - _pos
	err.y = 0.0
	var gap := err.length()
	var still := _cap_vel.length() < 0.06 and not grab
	var want := _cap_vel + err * (0.0 if still and gap < 0.1 else (2.0 if still else 5.0))
	if grab:
		want = (err * 5.0).limit_length(1.5)
	var push := (9.0 if mood == Mood.CHASE else (5.0 if grab else 2.4)) * (1.0 + pow(gap / 0.14, 2.0) * 2.0)
	if not _steps or not _steps.standing:
		push = 60.0
		want = _cap_vel + err * 9.0
	var dv := (want - _vel).limit_length(push * dt)
	_vel += dv
	_acc = _acc.lerp(dv / dt, 1.0 - exp(-12.0 * dt))
	_pos += _vel * dt
	var left := to - _pos
	left.y = 0.0
	if left.length() > LAG_MAX and not grab:
		var fix := left - left.limit_length(LAG_MAX)
		_pos += fix * minf(1.0, dt * 30.0)
	_pos.y = lerpf(_pos.y, to.y, 1.0 - exp(-14.0 * dt))
	# Поворот: голова и плечи — в _posture; таз — последним. Услышал — полсекунды корпус не двигается
	var moving := _vel.length() > 0.15
	var aim := yaw
	if mood == Mood.HEARD and _heard_t < 0.55:
		aim = _yaw
	var s := _spring(0.0, _yaw_v, _turn(_yaw, aim), 8.0 if moving or grab else 4.2, 1.0, dt)
	_yaw = wrapf(_yaw + s[0], -PI, PI)
	_yaw_v = s[1]
	_frame = Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * _k), _pos)


## Корпус, шея, голова, плечи и инерция рук: добавки к клипу (_extra — повороты по модели).
func _posture(dt: float) -> void:
	_extra.clear()
	var scene := 1.0 - _legs_w
	var pose: Array = POSTURE[mood]
	var fwd := Vector3(sin(_yaw), 0, cos(_yaw))
	var side := Vector3(fwd.z, 0, -fwd.x)
	var ax := clampf(_acc.dot(fwd), -7.0, 7.0)
	var az := clampf(_acc.dot(side), -7.0, 7.0)
	var speed := _vel.length()
	# Наклон: вперёд в разгоне, назад на остановке, внутрь поворота
	var bank := clampf(speed * _yaw_v * 0.05, -0.16, 0.16)
	var fix: Array = STRAIGHTEN.get(_clip, [0.0, 0.0])
	var bow: float = pose[0]
	if mood == Mood.CHASE and reach_at != Vector3.INF:
		# Вплотную выпрямляется: тянется руками, а не бодает
		bow *= lerpf(-0.2, 1.0, smoothstep(0.8, 1.7, Vector2(reach_at.x - _pos.x, reach_at.z - _pos.z).length()))
	var want := Vector3(deg_to_rad(bow + fix[0]) + ax * 0.035, 0.0, -az * 0.03 - bank)
	var s := _spring(_lean, _lean_v, want, 6.5, 0.5, dt)
	_lean = s[0]
	_lean_v = s[1]
	# Плечи и голова поворачиваются раньше таза
	var host_yaw := atan2(_skel.global_basis.z.x, _skel.global_basis.z.z)
	var chest_to := host_yaw
	var head_to := host_yaw
	var ear := 0.0
	var quick := 9.0
	if look_at != Vector3.INF and mood != Mood.GRAB:
		var to := look_at - _pos
		if Vector2(to.x, to.z).length() > 0.2:
			head_to = atan2(to.x, to.z)
	if mood == Mood.HEARD:
		# Ухом к звуку: голова не смотрит на шум, а подставляет ухо
		var turn := _turn(_yaw, head_to)
		ear = 1.0 if turn >= 0.0 else -1.0
		head_to -= ear * 0.75 * smoothstep(0.3, 1.0, absf(turn))
		quick = 3.0
		if _heard_t < 0.35:
			chest_to = _chest_yaw
	elif mood == Mood.SEARCH:
		head_to += 0.5 * sin(_time * 1.1 + _seed) * (1.0 if speed < 0.2 else 0.5)
		quick = 5.0
	head_to = _yaw + clampf(_turn(_yaw, head_to), -1.3, 1.3)
	s = _spring(0.0, _chest_v, _turn(_chest_yaw, chest_to), 6.2, 0.85, dt)
	_chest_yaw = wrapf(_chest_yaw + s[0], -PI, PI)
	_chest_v = s[1]
	s = _spring(0.0, _head_v, _turn(_head_yaw, head_to), quick, 0.85, dt)
	_head_yaw = wrapf(_head_yaw + s[0], -PI, PI)
	_head_v = s[1]
	var twist := clampf(_turn(_yaw, _chest_yaw), -0.7, 0.7) * _legs_w
	var head := clampf(_turn(_yaw, _head_yaw) - twist, -1.15, 1.15) * _legs_w
	# Голова: вниз и набок; ищет — принюхивается короткими кивками вверх
	var tip := Vector3(deg_to_rad(pose[1] + fix[1]), 0.0, deg_to_rad(tilt))
	if mood == Mood.HEARD:
		tip.z = deg_to_rad(-17.0) * ear
	elif mood == Mood.SEARCH:
		var sniff := maxf(0.0, sin(_time * 0.9 + _seed))
		tip.x -= deg_to_rad(12.0) * sniff + deg_to_rad(4.0) * sin(_time * 11.0) * smoothstep(0.75, 1.0, sniff)
	elif mood == Mood.CHASE:
		tip.z += 0.12 * sin(_time * 5.3 + _seed)
	s = _spring(_head_tip, _head_tip_v, tip, 4.0 if mood == Mood.HEARD else 7.0, 0.7, dt)
	_head_tip = s[0]
	_head_tip_v = s[1]
	# Рывок головы отдаёт в плечи: сами плечи дёргаются слабее и позже
	s = _spring(_recoil, _recoil_v, jerk, 19.0, 0.35, dt)
	_recoil = s[0]
	_recoil_v = s[1]
	var up := Quaternion(Vector3.UP, twist * 0.3)
	var lean := _quat(Vector3(_lean.x, 0.0, _lean.z) * _legs_w)
	_extra[_id.Spine] = Quaternion.IDENTITY.slerp(lean, 0.45) * up
	_extra[_id.Chest] = Quaternion.IDENTITY.slerp(lean, 0.35) * Quaternion(Vector3.UP, twist * 0.35)
	_extra[_id.UpperChest] = Quaternion.IDENTITY.slerp(lean, 0.2) * Quaternion(Vector3.UP, twist * 0.35) \
		* Quaternion.from_euler(jerk_rot * _recoil * -0.32)
	# Голова частично держит горизонт, когда корпус наклонён
	var level := _quat(Vector3(_lean.x, 0.0, _lean.z) * -0.6 * _legs_w)
	var nod := _quat(_head_tip * _legs_w)
	_extra[_id.Neck] = Quaternion.IDENTITY.slerp(level * nod, 0.45) * Quaternion(Vector3.UP, head * 0.4) \
		* Quaternion.from_euler(jerk_rot * jerk * 0.6)
	_extra[_id.Head] = Quaternion.IDENTITY.slerp(level * nod, 0.55) * Quaternion(Vector3.UP, head * 0.6) \
		* Quaternion.from_euler(jerk_rot * jerk * 0.6)
	for b: int in [_id.LeftShoulder, _id.RightShoulder]:
		_extra[b] = Quaternion(Vector3.BACK, (0.3 if b == _id.LeftShoulder else -0.3) * _recoil * _legs_w)
	# Руки висят и отстают от плеч, как маятник
	s = _spring(_swing, _swing_v, Vector3(ax * 0.05, 0.0, -az * 0.05 + _yaw_v * 0.05), 5.5, 0.28, dt)
	_swing = (s[0] as Vector3).limit_length(0.6)
	_swing_v = s[1]
	for f in 2:
		var free: float = (1.0 - _arm_w[f]) * _legs_w
		_extra[_id[ARMS[f][0]]] = _quat(_swing * free)
		_extra[_id[ARMS[f][1]]] = _quat(_swing * 0.5 * free)
	if scene > 0.0:
		_extra[_id.Neck] = Quaternion.IDENTITY.slerp(_extra[_id.Neck], _legs_w)


## Прямая кинематика от кости from: глобальные повороты и места по модели.
func _forward(from: int) -> void:
	if from <= 1:
		_g[0] = _rest_g[0]
		_at[0] = _rest_at[0]
	var hip := _hip_was
	hip.y -= _floor_s
	for b in range(from, _n):
		var p := _parent[b]
		var g := _g[p] * _q[b]
		if _extra.has(b):
			g = (_extra[b] as Quaternion) * g
		_g[b] = g.normalized()
		_at[b] = hip if b == _id.Hips else _at[p] + _g[p] * _rest_pos[b]


## Двухзвенная цепь: кость a дотягивает конец c до точки to; pole — куда смотрит сгиб. Остаток цепи едет следом.
func _solve(a: int, b: int, c: int, to: Vector3, pole: Vector3, w: float, soft := 0.0) -> void:
	var la := _rest_pos[b].length()
	var lb := _rest_pos[c].length()
	var from := _at[a]
	var line := to - from
	var d := line.length()
	if soft > 0.0 and d > la + lb - soft:
		# Почти прямая нога не «щёлкает» коленом: тянется всё медленнее
		d = la + lb - soft * exp((la + lb - soft - d) / soft)
	d = clampf(d, absf(la - lb) + 0.02, (la + lb) * 0.999)
	var dir := line.normalized()
	var cos_a := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var out := pole - dir * pole.dot(dir)
	if out.length_squared() < 1e-6:
		out = Vector3.BACK - dir * dir.z
	var joint := from + dir * la * cos_a + out.normalized() * la * sqrt(1.0 - cos_a * cos_a)
	var end := from + dir * d
	var ga := Quaternion((_g[a] * _rest_pos[b]).normalized(), (joint - from).normalized()) * _g[a]
	ga = _g[a].slerp(ga, w).normalized()
	_at[b] = from + ga * _rest_pos[b]
	var gb := ga * _g[a].inverse() * _g[b]
	gb = _g[b].slerp(Quaternion((gb * _rest_pos[c]).normalized(), (end - joint).normalized()) * gb, w)
	_g[a] = ga
	_g[b] = gb.normalized()
	_at[c] = _at[b] + _g[b] * _rest_pos[c]


# ─── Руки ────────────────────────────────────────────────────────────────────

func _reach(dt: float) -> void:
	for f in 2:
		var out := 1.0 if f == 0 else -1.0
		var a: int = _id[ARMS[f][0]]
		var b: int = _id[ARMS[f][1]]
		var c: int = _id[ARMS[f][2]]
		var long := _rest_pos[b].length() + _rest_pos[c].length()
		var shoulder := _at[a]
		var goal := _at[c]
		var w := 0.0
		match mood:
			Mood.CHASE:
				# Тянется к герою обеими, но неровно: то одна дальше, то другая
				var beat := sin(_time * 4.1 + _seed + f * 2.3)
				var dir := _to_hero(shoulder)
				var far := long * (0.86 + 0.12 * beat)
				if reach_at != Vector3.INF:
					# Вплотную руки упираются в героя, а не проходят насквозь
					var gap := _frame.affine_inverse() * reach_at - shoulder
					far = minf(far, maxf(Vector2(gap.x, gap.z).length() - 0.32, long * 0.35))
				goal = shoulder + dir * far + Vector3(out * 0.05, -0.05 + 0.06 * sin(_time * 3.1 + f * 1.7), 0.0)
				w = 1.0
			Mood.GRAB:
				if reach_at != Vector3.INF:
					goal = _frame.affine_inverse() * reach_at + Vector3(out * 0.1, 0.0, -0.13)
					# Низкий святой берёт за грудь, а не за шею
					goal.y = minf(goal.y, shoulder.y + long * 0.35)
				w = 1.0
			Mood.SEARCH:
				if f == 1 and _legs_w > 0.5:
					# Водит правой перед собой, как слепой
					var sweep := 0.75 * sin(_time * 1.35 + _seed)
					var lift := 0.1 * sin(_time * 2.2 + _seed)
					goal = shoulder + Vector3(sin(sweep + 0.25), -0.34 + lift, cos(sweep + 0.25)).normalized() * long * 0.93
					w = 1.0
		_arm_w[f] = move_toward(_arm_w[f], w, dt / (0.3 if mood == Mood.GRAB else 0.45))
		if _arm_w[f] <= 0.001:
			_arm_at[f] = _at[c]
			_arm_v[f] = Vector3.ZERO
			continue
		var s := _spring(_arm_at[f], _arm_v[f], goal if w > 0.0 else _at[c], 11.0 if mood == Mood.GRAB else 8.0, 0.9, dt)
		_arm_at[f] = s[0]
		_arm_v[f] = s[1]
		var k := smoothstep(0.0, 1.0, _arm_w[f])
		_solve(a, b, c, _arm_at[f], Vector3(out * 0.75, -0.75, -0.2), k)
		# Ладонь вниз и вперёд, продолжает предплечье
		var fore := (_at[c] - _at[b]).normalized()
		var straight := Quaternion((_rest_g[c] * _rest_pos[_first_child(c)]).normalized(), (fore + Vector3(0.0, 0.25, 0.0)).normalized()) * _rest_g[c]
		_g[c] = (_g[b] * _q[c]).slerp(straight, k * 0.8).normalized()
		_carry(c)


func _to_hero(shoulder: Vector3) -> Vector3:
	var dir := Vector3(0.0, -0.05, 1.0)
	if reach_at != Vector3.INF:
		dir = _frame.affine_inverse() * reach_at - shoulder
		var yaw := clampf(atan2(dir.x, dir.z), -0.7, 0.7)
		dir = Vector3(sin(yaw), clampf(dir.y / maxf(Vector2(dir.x, dir.z).length(), 0.3), -0.35, 0.25), cos(yaw))
	return dir.normalized()


func _first_child(b: int) -> int:
	for c in range(b + 1, _n):
		if _parent[c] == b:
			return c
	return b


## Дети кости b — за ней (пальцы за кистью).
func _carry(b: int) -> void:
	for c in range(b + 1, _n):
		var p := _parent[c]
		if p == b or (p > b and _is_under(p, b)):
			_g[c] = _g[p] * _q[c]
			_at[c] = _at[p] + _g[p] * _rest_pos[c]


func _is_under(c: int, b: int) -> bool:
	while c > b:
		c = _parent[c]
	return c == b


# ─── Ступни ──────────────────────────────────────────────────────────────────

func _feet(dt: float, full: bool) -> void:
	if _legs_w <= 0.0:
		for f in 2:
			foot_state[f] = Foot.DOWN
			var t: int = _id[ClipSteps.LEGS[f][3]]
			ball[f] = _frame * _at[t]
			_lock[f] = ball[f]
			_lock_yaw[f] = _yaw + _clip_yaw(f)
			_heel[f] = 0.0
		return
	var space := _skel.get_world_3d().direct_space_state
	var speed := Vector2(_vel.x, _vel.z).length()
	var pace := _steps.loop_speed * maxf(_ch.anim.speed_scale, 0.01)
	var warp := clampf(speed / pace, 0.0, 1.8) if _walking and pace > 0.0 else 1.0
	# Разворот на ходу: скорость проходит через ноль, а размах шага — нет
	_warp = maxf(warp, lerpf(_warp, warp, 1.0 - exp(-14.0 * dt))) if _ready_now else warp
	warp = _warp
	var phase := _steps.phase_index(_ch.anim.current_animation_position)
	# Куда ступни встали бы по клипу; стоя — под тем, как тело повернётся
	var host_yaw := atan2(_skel.global_basis.z.x, _skel.global_basis.z.z)
	var ahead := 0.0 if _walking or (mood == Mood.HEARD and _heard_t < 0.55) else clampf(_turn(_yaw, host_yaw), -0.8, 0.8) * 0.75
	var stand := Transform3D(Basis(Vector3.UP, _yaw + ahead).scaled(Vector3.ONE * _k), _pos)
	var want := [Vector3.ZERO, Vector3.ZERO]
	var want_yaw := [0.0, 0.0]
	var pitch := [0.0, 0.0]
	for f in 2:
		var ft: int = _id[ClipSteps.LEGS[f][2]]
		var to: int = _id[ClipSteps.LEGS[f][3]]
		var p := _at[to]
		p.x *= width if _steps.standing else 1.0
		if _walking:
			p.z = _steps.middle + (p.z - _steps.middle) * warp * stride
			# Не дальше, чем достаёт нога (мягко)
			var hz := _at[_id.Hips].z
			var most := STRIDE_MAX * _leg(f)
			p.z = hz + most * tanh((p.z - hz) / most)
		var w := stand * p
		var high := maxf(p.y - _rest_at[to].y, 0.0) * _k
		_land[f] = _steps.until_contact(f, phase, _early[f]) / maxf(_ch.anim.speed_scale, 0.3) if _walking else 0.0
		# Поднимается от земли плавно, к опоре ступня уже у земли
		if _walking:
			high *= smoothstep(0.0, 0.14, _land[f]) * (smoothstep(0.0, 0.2, _air[f]) if foot_state[f] == Foot.SWING else 0.0)
		if not _ready_now:
			_ground[f] = _pos.y
		var gy := FootGround.height(space, w, _pos.y, _skip) if full else _pos.y
		if full and foot_state[f] == Foot.SWING and _land[f] > 0.1:
			# Заранее поднимает ногу над следующей ступенью
			gy = maxf(gy, FootGround.height(space, w + _vel.limit_length(1.0) * 0.22, _pos.y, _skip))
		var gs := _spring(_ground[f], _ground_v[f], gy, 20.0, 1.0, dt) if _ready_now else [gy, 0.0]
		_ground[f] = gs[0]
		_ground_v[f] = gs[1]
		w.y = _ground[f] + high
		want[f] = w
		_want_v[f] = (w - (_want_was[f] as Vector3)) / dt if _ready_now else Vector3.ZERO
		if (_want_v[f] as Vector3).length() > 6.0:
			_want_v[f] = Vector3.ZERO
		_want_was[f] = w
		want_yaw[f] = _yaw + ahead + _clip_yaw(f)
		pitch[f] = ClipSteps.pitch(_at[ft], p if not _walking else _at[to], _rest_drop(f)) - _steps.flat[f]
	for f in 2:
		if not _ready_now:
			foot_state[f] = Foot.DOWN
			_plant(f, want[f], want_yaw[f])
		var contact: bool = not _walking or _steps.contact[f][phase]
		var far := _too_far(f)
		var o := 1 - f
		_air[f] += dt
		match foot_state[f]:
			Foot.DOWN:
				if _walking:
					if not contact or far:
						_lift(f, want[f], want_yaw[f])
						_early[f] = contact
				elif far:
					_step(f, 0.2)
				elif _hold <= 0.0 and foot_state[o] == Foot.DOWN and _air[f] > 0.06:
					# Стоя: ступня далеко от своего места — переступить (первой та, что дальше)
					var off := _off_place(f, want[f], want_yaw[f])
					if off > 1.0 and off >= _off_place(o, want[o], want_yaw[o]):
						_step(f, 0.36)
			Foot.SWING:
				# Отрывается плавно: и место, и скорость ступни сходятся к клипу по инерции
				var j: Vector3 = _slip_v[f] + _slip[f] * SLIP_RATE
				_slip[f] = (_slip[f] + j * dt) * exp(-SLIP_RATE * dt)
				_slip_v[f] = (_slip_v[f] - j * SLIP_RATE * dt) * exp(-SLIP_RATE * dt)
				_slip_yaw[f] *= exp(-dt / 0.13)
				if not _walking:
					_step(f, 0.3)
				elif not contact:
					_early[f] = false
				elif _air[f] > 0.09 and (not _early[f] or _air[f] > 0.6) and _in_reach(f, want[f] + _slip[f], 0.45):
					var here: Vector3 = want[f] + _slip[f]
					if absf(here.y - (FootGround.height(space, here, _pos.y, _skip) if full else _pos.y)) < 0.022:
						_plant(f, here, want_yaw[f] + _slip_yaw[f])
						stepped.emit(_lock[f])
			Foot.STEP:
				if _walking and _air[f] > 0.05:
					_lift(f, want[f], want_yaw[f])
				elif _air[f] >= _step_time[f]:
					_plant(f, _step_goal(f, want[f]), want_yaw[f] if _hold <= 0.0 else _from_yaw[f])
					stepped.emit(_lock[f])
	# Где ступни сейчас
	var out := [Vector3.ZERO, Vector3.ZERO]
	var yaw := [0.0, 0.0]
	for f in 2:
		match foot_state[f]:
			Foot.DOWN:
				# Высота доводится до видимой поверхности, по плоскости стоит как вкопанная
				if full:
					var g := FootGround.height(space, _lock[f], _pos.y, _skip)
					_lock[f].y = lerpf(_lock[f].y, g, 1.0 - exp(-dt * 26.0))
				out[f] = _lock[f]
				yaw[f] = _lock_yaw[f]
				_tilt_foot(f, maxf(pitch[f], 0.0) if _walking else 0.0, dt)
			Foot.SWING:
				out[f] = want[f] + _slip[f]
				var arc := sin(_air[f] / (_air[f] + _land[f] + 0.02) * PI) * 0.05 * smoothstep(0.0, 0.1, _air[f])
				out[f].y = maxf(out[f].y, _ground[f] + _slip[f].y + arc)
				yaw[f] = want_yaw[f] + _slip_yaw[f]
				_tilt_foot(f, clampf(pitch[f], -0.35, 1.1), dt)
			Foot.STEP:
				var t := clampf(_air[f] / _step_time[f], 0.0, 1.0)
				var e := smoothstep(0.0, 1.0, t)
				var goal := _step_goal(f, want[f])
				out[f] = (_from[f] as Vector3).lerp(goal, e)
				var high := maxf(0.07 * sin(t * PI), 0.0)
				out[f].y = lerpf(_from[f].y, goal.y, e) + high
				yaw[f] = _from_yaw[f] + _turn(_from_yaw[f], want_yaw[f] if _hold <= 0.0 else _from_yaw[f]) * e
				_tilt_foot(f, 0.5 * sin(t * PI) * (1.0 - t), dt)
	for f in 2:
		_turned[f] = yaw[f]
	_pelvis(dt, out, yaw)
	var inv := _frame.affine_inverse()
	var sole := Vector3.UP * _rest_at[_id.LeftToes].y
	for f in 2:
		_place_leg(f, inv * (out[f] as Vector3) + sole, yaw[f] - _yaw)
		ball[f] = _frame * (_at[_id[ClipSteps.LEGS[f][3]]] - sole) if foot_state[f] == Foot.SWING else out[f]


func _tilt_foot(f: int, to: float, dt: float) -> void:
	var s := _spring(_heel[f], _heel_v[f], to, 21.0, 1.0, dt)
	_heel[f] = s[0]
	_heel_v[f] = s[1]


func _step_goal(f: int, want: Vector3) -> Vector3:
	var g: Vector3 = want
	if _hold > 0.0:
		# Замер на полушаге: ставит ногу там, где она висела
		g = _from[f]
	g.y = _ground[f]
	return g


func _rest_drop(f: int) -> float:
	return ClipSteps.pitch(_rest_at[_id[ClipSteps.LEGS[f][2]]], _rest_at[_id[ClipSteps.LEGS[f][3]]], 0.0)


## Насколько клип разворачивает стопу наружу относительно позы покоя, рад.
func _clip_yaw(f: int) -> float:
	var a := _at[_id[ClipSteps.LEGS[f][3]]] - _at[_id[ClipSteps.LEGS[f][2]]]
	var r := _rest_at[_id[ClipSteps.LEGS[f][3]]] - _rest_at[_id[ClipSteps.LEGS[f][2]]]
	# Носок смотрит вниз — направление ненадёжно
	var sure := smoothstep(0.3, 0.8, Vector2(a.x, a.z).length() / Vector2(r.x, r.z).length())
	return clampf(_turn(atan2(r.x, r.z), atan2(a.x, a.z)), -0.4, 0.4) * sure


## Ступня не на месте: больше 1 — пора переступить.
func _off_place(f: int, want: Vector3, yaw: float) -> float:
	var d: Vector3 = want - _lock[f]
	d.y = 0.0
	return maxf(d.length() / 0.12, absf(_turn(_lock_yaw[f], yaw)) / 0.38)


func _plant(f: int, at: Vector3, yaw: float) -> void:
	foot_state[f] = Foot.DOWN
	_lock[f] = at
	_lock_yaw[f] = yaw
	_air[f] = 0.0


func _lift(f: int, want: Vector3, yaw: float) -> void:
	var here: Vector3 = _lock[f] if foot_state[f] == Foot.DOWN else ball[f]
	_slip[f] = here - want
	_slip_v[f] = (-(_want_v[f] as Vector3) if foot_state[f] == Foot.DOWN else Vector3.ZERO).limit_length(0.6 + _vel.length() * 1.3)
	_slip_yaw[f] = _turn(yaw, _turned[f])
	_early[f] = false
	_slip_v[f].y = 0.0
	foot_state[f] = Foot.SWING
	_air[f] = 0.0


func _step(f: int, time: float) -> void:
	_from[f] = ball[f]
	if foot_state[f] == Foot.DOWN:
		_from[f] = _lock[f]
	_from_yaw[f] = _turned[f]
	_step_time[f] = time
	foot_state[f] = Foot.STEP
	_air[f] = 0.0


## Нога не достаёт до своего места, даже на носке.
func _too_far(f: int) -> bool:
	# С опережением: через кадр-другой тело уйдёт ещё дальше
	return not _in_reach(f, _lock[f] - _vel * 0.025 * smoothstep(0.9, 1.8, _vel.length()), 0.8)


## Достаёт ли нога до места at, если поднять пятку на heel.
func _in_reach(f: int, at: Vector3, heel: float) -> bool:
	var hip := _at[_id[ClipSteps.LEGS[f][0]]]
	hip.y += _drop
	var here := _frame.affine_inverse() * at
	var yaw := _turn(_yaw, _turned[f])
	return minf(hip.distance_to(_ankle(f, here, yaw, heel)), hip.distance_to(_ankle(f, here, yaw, 0.0))) < _leg(f)


func _leg(f: int) -> float:
	return _rest_pos[_id[ClipSteps.LEGS[f][1]]].length() + _rest_pos[_id[ClipSteps.LEGS[f][2]]].length()


## Таз: опускается к нижней ступне и ровно настолько, чтобы стоящие ноги доставали до земли.
func _pelvis(dt: float, out: Array, yaw: Array) -> void:
	var low := clampf(minf(_ground[0], _ground[1]) - _pos.y, -0.3, 0.1)
	var inv := _frame.affine_inverse()
	var need := 0.0
	for f in 2:
		if foot_state[f] == Foot.SWING and _land[f] > 0.25:
			continue
		var hip := _at[_id[ClipSteps.LEGS[f][0]]]
		var ankle := _ankle(f, inv * (out[f] as Vector3) + Vector3.UP * _rest_at[_id.LeftToes].y, yaw[f] - _yaw, maxf(_heel[f], 0.35 if _walking and (inv * (out[f] as Vector3)).z < hip.z else 0.0))
		var long := _leg(f) * 0.97
		var flat := Vector2(ankle.x - hip.x, ankle.z - hip.z).length()
		var reach := sqrt(maxf(long * long - flat * flat, 0.01))
		need = maxf(need, hip.y - ankle.y - reach)
	var to := minf(low / _k * 0.6, 0.0) if need < 0.01 else -need
	if low > 0.0:
		to = maxf(to, low / _k * 0.5)
	to = minf(to, -SINK.get(mood, 0.02))
	var s := _spring(_drop, _drop_v, clampf(to, -0.24, 0.06), 15.0, 1.0, dt)
	_drop = s[0]
	_drop_v = s[1]
	for b in range(1, _n):
		_at[b].y += _drop * _legs_w


## Щиколотка, когда подушечка стопы в точке at, стопа повёрнута на yaw и пятка поднята на heel.
func _ankle(f: int, at: Vector3, yaw: float, heel: float) -> Vector3:
	var ft: int = _id[ClipSteps.LEGS[f][2]]
	var to: int = _id[ClipSteps.LEGS[f][3]]
	return at + _foot_turn(f, yaw, heel) * (_rest_at[ft] - _rest_at[to])


## Поворот стопы от позы покоя.
func _foot_turn(f: int, yaw: float, heel: float) -> Quaternion:
	var d := _rest_at[_id[ClipSteps.LEGS[f][3]]] - _rest_at[_id[ClipSteps.LEGS[f][2]]]
	d.y = 0.0
	return Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.UP.cross(d.normalized()), heel)


func _place_leg(f: int, at: Vector3, yaw: float) -> void:
	var up: int = _id[ClipSteps.LEGS[f][0]]
	var lo: int = _id[ClipSteps.LEGS[f][1]]
	var ft: int = _id[ClipSteps.LEGS[f][2]]
	var to: int = _id[ClipSteps.LEGS[f][3]]
	var hip := _at[up]
	var bend := _at[lo] - (_at[up] + _at[ft]) * 0.5
	var long := _leg(f) * 0.995
	var heel: float = _heel[f]
	var ankle := _ankle(f, at, yaw, heel)
	# Не достаёт — поднимается на носок, ровно насколько надо
	if hip.distance_to(ankle) > long and at.z < hip.z + 0.06:
		var lo_h := heel
		# В полёте на носок не тянется: просто ещё не достала до земли
		var hi_h := maxf(heel, 0.6 if foot_state[f] == Foot.SWING else 1.25)
		for i in 8:
			heel = (lo_h + hi_h) * 0.5
			if hip.distance_to(_ankle(f, at, yaw, heel)) > long:
				lo_h = heel
			else:
				hi_h = heel
		if foot_state[f] != Foot.SWING:
			_heel_v[f] = maxf(_heel_v[f], 0.0)
			_heel[f] = heel
	heel = move_toward(_shown[f], heel, 0.15) if _ready_now else heel
	ankle = _ankle(f, at, yaw, heel)
	_shown[f] = heel
	var face := Vector3(sin(yaw * 0.6), 0.0, cos(yaw * 0.6))
	var w := _legs_w
	var pole := face * 0.12 + Vector3(bend.x * 0.5, 0.0, maxf(bend.z, 0.0))
	_soft[f] = move_toward(_soft[f], 1.0 if foot_state[f] == Foot.SWING else 0.0, 0.08)
	_pole[f] = pole if not _ready_now else (_pole[f] as Vector3).lerp(pole, 0.25)
	_solve(up, lo, ft, ankle, _pole[f], w, 0.05 * _soft[f])
	var turn := _foot_turn(f, yaw, heel)
	_g[ft] = (_g[lo] * _q[ft]).slerp(turn * _rest_g[ft], w).normalized()
	_at[to] = _at[ft] + _g[ft] * _rest_pos[to]
	# Пальцы лежат на земле, пока пятка поднимается
	var flat := _foot_turn(f, yaw, minf(heel, 0.0) if foot_state[f] != Foot.SWING else heel * 0.5)
	_g[to] = (_g[ft] * _q[to]).slerp(flat * _rest_g[to], w).normalized()
	_carry(to)


# ─── Запись позы и ткань ─────────────────────────────────────────────────────

func _write() -> void:
	# Кость Root ставит модель туда, где видимое тело (капсула и узел модели остаются на месте)
	var root := _skel.global_transform.affine_inverse() * _frame
	var rq := root.basis.get_rotation_quaternion()
	_skel.set_bone_pose_position(0, root * _rest_at[0])
	_skel.set_bone_pose_rotation(0, rq * _rest_g[0])
	_skel.set_bone_pose_position(_id.Hips, _g[0].inverse() * (_at[_id.Hips] - _at[0]))
	for b in range(1, _n):
		_skel.set_bone_pose_rotation(b, (_g[_parent[b]].inverse() * _g[b]).normalized())


func _dress(dt: float, full: bool) -> void:
	var hb: int = _id.Hips
	var hip := Transform3D(Basis(_g[hb] * _rest_g[hb].inverse()), _at[hb])
	hip.origin -= hip.basis * _rest_at[hb]
	var legs := []
	var turn := [[], []]
	for f in 2:
		var pts := PackedVector3Array()
		for i in 4:
			var b: int = _id[ClipSteps.LEGS[f][i]]
			pts.append(_at[b])
			if i < 2:
				var tb := Basis(_g[b] * _rest_g[b].inverse())
				turn[f].append(Transform3D(tb, _at[b] - tb * _rest_at[b]))
		legs.append(pts)
	var floor_y := (minf(_ground[0], _ground[1]) - _pos.y) / _k
	var out := _robe.update(dt, _frame, _vel, hip, legs, turn, 1.0 - _legs_w, floor_y if _legs_w > 0.5 else 0.0, not full)
	var hip_inv := Transform3D(Basis(_g[hb]), _at[hb]).affine_inverse()
	for row in 2:
		for c in Robe.COLUMNS:
			var l: Transform3D = hip_inv * (out[row][c] as Transform3D)
			_skel.set_bone_pose_position(_robe.bones[row][c], l.origin)
			_skel.set_bone_pose_rotation(_robe.bones[row][c], l.basis.get_rotation_quaternion())


func _far_robe() -> void:
	_steps = ClipSteps.of(_skel, _model, _ch.current) if _ch.current != "" else null
	_robe.reset()
