class_name HeroLegs
extends RefCounted
## Ноги и таз героя поверх мокапа (CLAUDE.md §8): клип остаётся основой (таз, колени, наклон стоп), а этот слой:
##   — ведёт все циклы движения одной фазой шага (phase): клипы не разъезжаются между собой, шаг — раз в столько же
##     метров, что и раньше (шум шагов для святых прежний);
##   — держит опорную ступню на месте в мире, переносит другую туда, где она понадобится через полшага (по настоящей
##     скорости: вперёд, назад, вбок, наискось — одинаково), на видимую ступень (FootGround);
##   — стоя и при повороте на месте переступает, когда ступня оказалась не на своём месте;
##   — ведёт таз: вес, просадка на ступени, разгон и остановка, вес с ноги на ногу стоя.
## Зовёт HeroBody: advance() — до анимации, apply() — из модификатора скелета, до позвоночника.
## Подход и приёмы — от святых (scripts/saint_body.gd); их слой от этого не зависит.

enum Foot { DOWN, SWING, STEP }

## Ступня встала на землю: какая (0 — левая) и с какой силой 0…1. Слышно ли — решает HeroBody.
signal planted(foot: int, force: float)

## Циклы движения: куда в них идут (x — влево, y — вперёд) и какую долю цикла ступня стоит.
const GAITS := {"walk": [Vector2(0, 1), 0.52], "walk_back": [Vector2(0, -1), 0.56], "strafe_left": [Vector2(1, 0), 0.55],
	"strafe_right": [Vector2(-1, 0), 0.55], "run": [Vector2(0, 1), 0.36], "run_back": [Vector2(0, -1), 0.36],
	"crouch_walk": [Vector2(0, 1), 0.5]}
## Дальше этого вперёд от таза ступня не ставится, м (назад — пока достаёт нога).
const FRONT := 0.38
const FRONT_RUN := 0.28
## Быстрее этого бедро и голень в переносе не поворачиваются, рад/с.
const SWING_TURN := 19.0
## Насколько быстро меняется скорость поворота сустава, рад/с² (17° за кадр при 60 к/с).
const TURN_JERK := 1070.0
## Стопа в переносе разворачивается не быстрее, рад/с.
const FOOT_TURN := 15.0
## Стоя ступня переступает, если ушла со своего места дальше: м и рад.
const OFF_PLACE := [0.13, 0.42]

## Важные числа — у HeroBody (@export), сюда их передаёт он.
var sway := 0.012
var lag := 0.03
var step_height := 0.055

## Фаза шага: 0 — встала левая, 0,5 — правая. rate — циклов в секунду.
var phase := 0.0
var rate := 0.0
var foot_state := [Foot.DOWN, Foot.DOWN]
## Насколько ноги ведёт слой: 0 — клип как есть (в воздухе, в режиме бога).
var weight := 0.0
## Идёт (по настоящей скорости, а не по клавишам).
var moving := false
## Насколько таз отошёл от среднего места клипа, м (по модели) — HeroBody гасит это в камере.
var hip_shift := Vector3.ZERO
## Ускорение тела, сглаженное (мир), м/с².
var accel := Vector3.ZERO
## Повороты бёдер и голеней от позы покоя и точки ног по модели — для подола туники.
var thigh := [[Transform3D(), Transform3D()], [Transform3D(), Transform3D()]]
var points := [PackedVector3Array(), PackedVector3Array()]
var vel := Vector3.ZERO

var _skel: Skeleton3D
var _player: Player
var _skip: Array[RID] = []
var _clips := {}
var _homes := {}
var _b := {}
var _rest := {}
var _len := [0.8, 0.8]
var _ready_now := false
var _was_moving := false
var _next := 0
var _pos := Vector3.ZERO
var _pos_step := Vector3.ZERO
var _lock := [Vector3.ZERO, Vector3.ZERO]
var _yaw := [0.0, 0.0]
var _from := [Vector3.ZERO, Vector3.ZERO]
var _from_yaw := [0.0, 0.0]
var _at := [Vector3.ZERO, Vector3.ZERO]
var _air := [0.0, 0.0]
## Доля переноса 0…1 и куда ступня метит (от капсулы, мир).
var _u := [0.0, 0.0]
var _goal := [Vector3.ZERO, Vector3.ZERO]
var _time := [0.2, 0.2]
var _heel := [0.0, 0.0]
var _heel_v := [0.0, 0.0]
var _shown := [0.0, 0.0]
var _ground := [0.0, 0.0]
var _ground_v := [0.0, 0.0]
var _drop := 0.0
var _drop_v := 0.0
var _lean := Vector3.ZERO
var _lean_v := Vector3.ZERO
var _vel_was := Vector3.ZERO
var _t := 0.0
var _pole := [Vector3.BACK, Vector3.BACK]
var _duty := 0.52
var _dt := 0.016
var _leg_q := [[Quaternion(), Quaternion()], [Quaternion(), Quaternion()]]
var _leg_v := [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]
var _vel_soft := Vector3.ZERO
## Насколько нога не успела за ступнёй, м (SWING_TURN): не догнала — ещё не встала.
var _miss := [0.0, 0.0]
var _early := [false, false]
var _hips := Transform3D()
var _still_t := 1.0


func setup(skel: Skeleton3D, player: Player, stand: Animation) -> void:
	_skel = skel
	_player = player
	_skip = [player.get_rid()]
	for f in 2:
		for i in 4:
			var n: String = ClipSteps.LEGS[f][i]
			_b[n] = skel.find_bone(n)
			_rest[n] = skel.get_bone_global_rest(_b[n])
		_len[f] = skel.get_bone_rest(_b[ClipSteps.LEGS[f][1]]).origin.length() + skel.get_bone_rest(_b[ClipSteps.LEGS[f][2]]).origin.length()
	_b.Hips = skel.find_bone("Hips")
	_rest.Hips = skel.get_bone_global_rest(_b.Hips)
	for c: String in GAITS:
		var s := ClipSteps.of(skel, "hero", c, GAITS[c][0])
		# Начало самой длинной опоры левой
		var from := 0
		var best := 0
		for i in ClipSteps.SAMPLES:
			var n := 0
			while n < ClipSteps.SAMPLES and s.contact[0][(i + n) % ClipSteps.SAMPLES]:
				n += 1
			if n > best:
				best = n
				from = i
		var a := Anims.library().get_animation(c)
		_clips[c] = {"start": float(from) / ClipSteps.SAMPLES, "end": float(from + best) / ClipSteps.SAMPLES, "len": s.length,
			"hips": _mean_hips(a)}
	for e: Array in [["stand", stand], ["crouch_idle", Anims.library().get_animation("crouch_idle")]]:
		_homes[e[0]] = _home(e[1])
		_clips[e[0]] = {"hips": _mean_hips(e[1])}


func _mean_hips(a: Animation) -> Vector3:
	var tr := a.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	var sum := Vector3.ZERO
	for i in 24:
		sum += a.position_track_interpolate(tr, a.length * i / 24.0) * _skel.motion_scale
	return sum / 24.0


## Где стоят ступни в позе стойки: носок (по модели, без высоты) и разворот стопы.
func _home(a: Animation) -> Dictionary:
	var out := {"at": [], "yaw": []}
	for f in 2:
		var g := Transform3D()
		var prev := Vector3.ZERO
		for n: String in ["Hips"] + ClipSteps.LEGS[f]:
			var l := _skel.get_bone_rest(_b[n])
			var rt := a.find_track(NodePath("%GeneralSkeleton:" + n), Animation.TYPE_ROTATION_3D)
			var pt := a.find_track(NodePath("%GeneralSkeleton:" + n), Animation.TYPE_POSITION_3D)
			if rt >= 0:
				l.basis = Basis(a.rotation_track_interpolate(rt, 0.0))
			if pt >= 0:
				l.origin = a.position_track_interpolate(pt, 0.0) * _skel.motion_scale
			prev = g.origin
			g = g * l
		out.at.append(g.origin)
		var d := g.origin - prev
		var r: Vector3 = _rest[ClipSteps.LEGS[f][3]].origin - _rest[ClipSteps.LEGS[f][2]].origin
		out.yaw.append(clampf(SaintBody._turn(atan2(r.x, r.z), atan2(d.x, d.z)), -0.35, 0.35))
	return out


## Сразу встать на обе ноги там, где тело (телепорт, конец полёта).
func reset() -> void:
	_ready_now = false


## Время клипа c по фазе шага; back — клип задом наперёд.
func clip_time(c: String, back := false) -> float:
	var e: Dictionary = _clips[c]
	return fposmod(e.end - phase if back else e.start + phase, 1.0) * float(e.len)


## До анимации: скорость и фаза. weights — веса клипов.
func advance(dt: float, weights: Dictionary) -> void:
	_t += dt
	var v := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var a := (v - _vel_was) / maxf(dt, 1e-3)
	_vel_was = v
	accel = accel.lerp(a.limit_length(20.0), 1.0 - exp(-dt * 18.0))
	vel = v
	moving = v.length() > (0.25 if moving else 0.4)
	var sum := 0.0
	var r := 0.0
	var d := 0.0
	for c: String in GAITS:
		var w: float = weights[c]
		sum += w
		# Клип быстрее или медленнее, чтобы шаг был по скорости (те же пределы, что были у TimeScale)
		r += w * clampf(Anims.scale_for(c, v.length()), 0.3, 2.0 if c == "crouch_walk" else 2.5) / float(_clips[c].len)
		d += w * float(GAITS[c][1])
	if sum > 0.02:
		rate = r / sum
		_duty = d / sum
	if moving and not _was_moving and sum < 0.3:
		# Первый шаг — той ногой, что сзади по ходу (стоят вровень — по очереди)
		var dir := v.normalized()
		var behind: float = ((_at[1] as Vector3) - (_at[0] as Vector3)).dot(dir)
		var f := 0 if behind > 0.05 else (1 if behind < -0.05 else _next)
		if foot_state[f] == Foot.DOWN and foot_state[1 - f] != Foot.DOWN:
			f = 1 - f
		phase = _duty + 0.001 if f == 0 else fposmod(_duty + 0.501, 1.0)
	elif moving:
		phase = fposmod(phase + rate * dt, 1.0)
	_was_moving = moving


## Через сколько секунд ступня встанет по фазе (0 — уже должна стоять). Подняли раньше срока — до следующей опоры.
func _scheduled(f: int) -> float:
	var p := fposmod(phase - 0.5 * f, 1.0)
	return 0.0 if p < _duty and not _early[f] else (1.0 - p) / maxf(rate, 0.3)


## Из модификатора скелета. ahead — куда оно сейчас повернётся (рад, плюс — влево),
## turning — поворачивается на месте; rungs — перекладины лестницы ([] — не на лестнице).
func apply(dt: float, weights: Dictionary, ahead: float, turning: bool, grounded: bool, ladder: Dictionary) -> void:
	_dt = dt
	var to_world := _skel.global_transform
	var inv := to_world.affine_inverse()
	# Куда смотрит модель (+Z скелета), в мире
	var yaw := atan2(to_world.basis.z.x, to_world.basis.z.z)
	var base := _player.global_position
	if base.distance_to(_pos) > 1.0:
		_ready_now = false
	_pos_step = base - _pos if _ready_now else Vector3.ZERO
	_pos = base
	weight = move_toward(weight, 1.0 if grounded else 0.0, dt / 0.12) if _ready_now else (1.0 if grounded else 0.0)
	var hips := _skel.get_bone_global_pose(_b.Hips)
	# Среднее место таза у клипов; таз — над серединой капсулы
	var mean := Vector3.ZERO
	var home := [Vector3.ZERO, Vector3.ZERO]
	var splay := [0.0, 0.0]
	var crouch := clampf(float(weights.crouch_idle) + float(weights.crouch_walk), 0.0, 1.0)
	for c: String in weights:
		mean += weights[c] * _clips[c].hips
	for f in 2:
		home[f] = (_homes.stand.at[f] as Vector3).lerp(_homes.crouch_idle.at[f], crouch)
		splay[f] = lerpf(_homes.stand.yaw[f], _homes.crouch_idle.yaw[f], crouch)
	var hip_at := hips.origin
	hip_at.x -= mean.x * (1.0 - float(weights.crouch_idle))
	if weight <= 0.0:
		hip_shift = Vector3.ZERO
		for f in 2:
			var toe: String = ClipSteps.LEGS[f][3]
			_at[f] = to_world * _skel.get_bone_global_pose(_b[toe]).origin
			_lock[f] = _at[f]
			_yaw[f] = yaw
			foot_state[f] = Foot.DOWN
			_air[f] = 1.0
		_ready_now = false
		_collect_legs()
		return
	# Разгон и остановка: таз догоняет капсулу; стоя вес медленно переходит с ноги на ногу
	var local_a := inv.basis * accel
	var s := SaintBody._spring(_lean, _lean_v, -local_a * lag / 14.0, 11.0, 0.6, dt)
	_lean = (s[0] as Vector3).limit_length(0.05)
	_lean_v = s[1]
	_still_t = 0.0 if moving or turning else _still_t + dt
	var rest_w := smoothstep(0.3, 2.0, _still_t)
	var shift := Vector3(_lean.x, 0.0, _lean.z)
	shift.x += (sin(_t * 0.83) + 0.5 * sin(_t * 0.37 + 1.3)) * sway * rest_w * (1.0 - 0.6 * crouch)
	hip_at += shift * weight

	_hips = Transform3D(hips.basis, hip_at)
	_step(dt, base, yaw, ahead, turning, home, splay, ladder)

	# Наклон стоп: в переносе — как в клипе, на опоре — от земли пятка поднимается, когда нога уже сзади
	var pose := []
	for f in 2:
		var ft := _skel.get_bone_global_pose(_b[ClipSteps.LEGS[f][2]]).origin
		var to := _skel.get_bone_global_pose(_b[ClipSteps.LEGS[f][3]]).origin
		var lo := _skel.get_bone_global_pose(_b[ClipSteps.LEGS[f][1]]).origin
		var up := _skel.get_bone_global_pose(_b[ClipSteps.LEGS[f][0]]).origin
		pose.append([up, lo, ft, to])
		var r: Vector3 = _rest[ClipSteps.LEGS[f][2]].origin - _rest[ClipSteps.LEGS[f][3]].origin
		var pitch := ClipSteps.pitch(ft, to, atan2(r.y, Vector2(r.x, r.z).length()))
		var want := 0.0
		if foot_state[f] == Foot.SWING:
			want = clampf(pitch, -0.3, 1.0) * smoothstep(0.0, 0.12, _scheduled(f)) if moving else 0.0
		elif foot_state[f] == Foot.DOWN and moving:
			want = clampf(pitch, 0.0, 0.7)
		elif foot_state[f] == Foot.STEP:
			var t := clampf(_air[f] / _time[f], 0.0, 1.0)
			want = 0.55 * sin(t * PI) * (1.0 - t)
		var hs := SaintBody._spring(_heel[f], _heel_v[f], want, 24.0, 1.0, dt)
		_heel[f] = hs[0]
		_heel_v[f] = hs[1]
	# Таз опускается ровно настолько, чтобы ноги доставали
	var need := 0.0
	var low := clampf(minf(_ground[0], _ground[1]) - base.y, -0.35, 0.1)
	for f in 2:
		if foot_state[f] == Foot.SWING and _scheduled(f) > 0.12:
			continue
		var hip := hip_at + hips.basis * _skel.get_bone_rest(_b[ClipSteps.LEGS[f][0]]).origin
		var here := inv * (_at[f] as Vector3)
		var heel := maxf(_heel[f], 0.45 if moving and (here - hip).dot(inv.basis * vel) < 0.0 else 0.0)
		var an := _ankle(f, here, _yaw[f] - yaw, heel)
		var long: float = _len[f] * 0.985
		var flat := Vector2(an.x - hip.x, an.z - hip.z).length()
		need = maxf(need, hip.y - an.y - sqrt(maxf(long * long - flat * flat, 0.01)))
	var drop := -need if need > 0.0 else minf(low * 0.5, 0.0)
	var ds := SaintBody._spring(_drop, _drop_v, clampf(drop, -0.3, 0.05), 17.0, 0.9, dt) if _ready_now else [clampf(drop, -0.3, 0.05), 0.0]
	_drop = ds[0]
	_drop_v = ds[1]
	hip_at.y += _drop * weight
	hip_shift = hip_at - Vector3(mean.x * float(weights.crouch_idle), mean.y, mean.z)
	_skel.set_bone_pose_position(_b.Hips, _skel.get_bone_global_pose(_skel.get_bone_parent(_b.Hips)).affine_inverse() * hip_at)
	hips.origin = hip_at
	for f in 2:
		_place(f, hips, pose[f], inv * (_at[f] as Vector3), _yaw[f] - yaw)
	_ready_now = true
	_collect_legs()
	for f in 2:
		var toe_y: float = (_rest[ClipSteps.LEGS[f][3]] as Transform3D).origin.y
		_miss[f] = (points[f] as PackedVector3Array)[3].distance_to(inv * (_at[f] as Vector3) + Vector3.UP * toe_y)
		if foot_state[f] == Foot.DOWN and _air[f] < dt * 1.5 and _miss[f] > 0.002 and moving:
			# Встала чуть раньше, чем нога догнала, — там и стоит
			var got := to_world * (points[f] as PackedVector3Array)[3]
			_lock[f] = Vector3(got.x, (_lock[f] as Vector3).y, got.z)


## Где ступни (мир): стоит, переносится, переступает.
func _step(dt: float, base: Vector3, yaw: float, ahead: float, turning: bool, home: Array, splay: Array, ladder: Dictionary) -> void:
	var space := _skel.get_world_3d().direct_space_state
	var speed := vel.length()
	var dir := vel / speed if speed > 0.01 else Vector3.ZERO
	var side := absf((Basis(Vector3.UP, yaw).inverse() * dir).x)
	_vel_soft = _vel_soft.lerp(vel, 1.0 - exp(-dt * 22.0))
	for f in 2:
		_air[f] += dt
		if fposmod(phase - 0.5 * f, 1.0) >= _duty:
			_early[f] = false
		var land := _scheduled(f)
		# Своё место под тазом: на ходу ноги ближе к середине; вбок — одна проходит перед другой
		var h: Vector3 = home[f]
		var turn := yaw
		if moving:
			h = Vector3((0.085 if f == 0 else -0.085) * (1.0 - 0.3 * smoothstep(2.5, 4.5, speed)), 0.0, 0.03 + (0.07 if f == 0 else -0.07) * side)
		else:
			turn += ahead
		h.y = 0.0
		var goal := Basis(Vector3.UP, turn) * h
		var goal_yaw: float = turn + float(splay[f]) * (0.5 if moving else 1.0)
		if moving:
			# Встанет вперёд на полопоры: пока стоит, тело пройдёт над ней
			var front := minf(speed * _duty / maxf(rate, 0.3) * 0.5 - 0.04, lerpf(FRONT, FRONT_RUN, smoothstep(2.4, 4.4, speed)))
			goal += dir * maxf(front, 0.0)
		# Рывок скорости (остановка, разворот) не бросает стопу в сторону: новое место нащупывает за ~0,1 с
		_goal[f] = goal if foot_state[f] == Foot.DOWN or not _ready_now else (_goal[f] as Vector3).lerp(goal, 1.0 - exp(-dt * 22.0))
		goal = base + _goal[f]
		if moving:
			goal += _vel_soft * land
		var rung := false
		if not ladder.is_empty():
			rung = true
			goal = _rung(f, base, ladder)
			goal_yaw = atan2(-(ladder.n as Vector3).x, -(ladder.n as Vector3).z)
		if not _ready_now:
			foot_state[f] = Foot.DOWN
			_ground[f] = goal.y if rung else FootGround.height(space, goal, base.y, _skip)
			_lock[f] = Vector3(goal.x, _ground[f], goal.z)
			_yaw[f] = goal_yaw
			_at[f] = _lock[f]
			_air[f] = 1.0
			continue
		var o := 1 - f
		match foot_state[f]:
			Foot.DOWN:
				if moving:
					if land > 0.0 or _too_far(f):
						_early[f] = land <= 0.0
						_lift(f, Foot.SWING)
						land = _scheduled(f)
				elif rung:
					if (goal - (_lock[f] as Vector3)).length() > 0.05 and foot_state[o] == Foot.DOWN:
						_lift(f, Foot.STEP, 0.2)
				elif foot_state[o] == Foot.DOWN and _air[f] > 0.03 or _too_far(f):
					var off := _off(f, goal, goal_yaw)
					# На повороте первой шагает нога с той стороны, куда поворот
					var other := base + Basis(Vector3.UP, turn) * Vector3(home[o].x, 0.0, home[o].z)
					var off_o := _off(o, other, turn + float(splay[o]))
					if turning:
						if (f == 0) == (ahead > 0.0):
							off_o *= 0.7
						else:
							off *= 0.7
					if off > 1.0 and off >= off_o or _too_far(f):
						_lift(f, Foot.STEP, clampf(0.3 / maxf(off * 0.55, 1.0), 0.15, 0.3) if turning else 0.26)
			Foot.SWING:
				if not moving:
					_lift(f, Foot.STEP, 0.2)
				elif land <= 0.0 and _near(f, Vector3(goal.x, _ground[f], goal.z)):
					_plant(f, clampf(speed / 4.6, 0.25, 1.0))
			Foot.STEP:
				if moving and land > 0.0:
					_lift(f, Foot.SWING)
				elif _air[f] >= _time[f]:
					_plant(f, 0.2)
		if foot_state[f] == Foot.DOWN:
			if not rung:
				var g := FootGround.height(space, _lock[f], base.y, _skip)
				_ground[f] = lerpf(_ground[f], g, 1.0 - exp(-dt * 28.0))
			_lock[f].y = _ground[f]
			_at[f] = _lock[f]
			_ground_v[f] = 0.0
			continue
		var left: float = land if foot_state[f] == Foot.SWING else _time[f] - _air[f]
		_u[f] = 1.0 if left <= dt * 0.5 else _u[f] + (1.0 - _u[f]) * minf(dt / left, 1.0)
		var u: float = _u[f]
		var e := u * u * (3.0 - 2.0 * u)
		# Земля под ступнёй — с запасом на следующую ступень
		var p := (_from[f] as Vector3).lerp(goal, e)
		var gy := goal.y
		if not rung:
			gy = FootGround.height(space, goal, base.y, _skip)
			if u < 0.8:
				gy = maxf(gy, FootGround.height(space, p, base.y, _skip))
		var gs := SaintBody._spring(_ground[f], _ground_v[f], gy, 26.0, 1.0, dt)
		_ground[f] = lerpf(gs[0], gy, smoothstep(0.75, 1.0, u))
		_ground_v[f] = gs[1]
		var high := step_height * (1.0 + 0.5 * smoothstep(2.0, 4.5, speed)) * _bump(pow(u, 0.85))
		if foot_state[f] == Foot.SWING:
			# Захлёст голени — из клипа
			var clip := _skel.get_bone_global_pose(_b[ClipSteps.LEGS[f][3]]).origin.y - 0.03
			high = maxf(high, 0.2 * tanh(maxf(clip, 0.0) / 0.2) * smoothstep(0.0, 0.3, u) * smoothstep(1.0, 0.5, u))
		p.y = lerpf(_from[f].y, _ground[f], smoothstep(0.0, 0.45, u)) + high
		# Быстрее, чем нога машет, стопа не летит (сбитый шаг, рывок мышью)
		var was := (_at[f] as Vector3) + _pos_step
		_at[f] = was + (p - was).limit_length((speed * 1.5 + 2.2) * dt)
		var turned: float = _from_yaw[f] + SaintBody._turn(_from_yaw[f], goal_yaw) * e
		_yaw[f] += clampf(SaintBody._turn(_yaw[f], turned), -FOOT_TURN * dt, FOOT_TURN * dt)


## Горка 0 → 1 → 0 без рывка на концах.
static func _bump(x: float) -> float:
	return 16.0 * x * x * (1.0 - x) * (1.0 - x)


func _lift(f: int, to: Foot, time := 0.2) -> void:
	_from[f] = _at[f]
	_from_yaw[f] = _yaw[f]
	_time[f] = time
	foot_state[f] = to
	_air[f] = 0.0
	_u[f] = 0.0


func _plant(f: int, force: float) -> void:
	foot_state[f] = Foot.DOWN
	_lock[f] = _at[f]
	_air[f] = 0.0
	_next = 1 - f
	planted.emit(f, force)


func _near(f: int, goal: Vector3) -> bool:
	return ((_at[f] as Vector3) + _pos_step).distance_to(goal) < 0.05 and _miss[f] < 0.012 or _air[f] > 0.8


func _off(f: int, goal: Vector3, yaw: float) -> float:
	var d: Vector3 = goal - (_lock[f] as Vector3)
	d.y = 0.0
	return maxf(d.length() / OFF_PLACE[0], absf(SaintBody._turn(_yaw[f], yaw)) / OFF_PLACE[1])


## Перекладина под ступнёй f на лестнице {foot, n, top}: через одну для левой и правой.
func _rung(f: int, base: Vector3, lad: Dictionary) -> Vector3:
	const GAP := 0.3
	var foot: Vector3 = lad.foot
	var n: Vector3 = lad.n
	var y := base.y - foot.y + 0.12
	var i := roundi(y / GAP)
	if posmod(i, 2) != f:
		i += 1 if y / GAP > i else -1
	var h := maxf(i * GAP, 0.0)
	var d := Player.LADDER_FOOT * (1.0 - clampf(h / Player.LADDER_RISE, 0.0, 1.0)) + 0.03
	var side := Vector3(-n.z, 0.0, n.x) * (0.1 if f == 0 else -0.1)
	return foot + n * d - side + Vector3.UP * h


func _too_far(f: int) -> bool:
	# С опережением на кадр-другой: иначе стопу успеет протащить
	var inv := _skel.global_transform.affine_inverse()
	var hip := _hips * _skel.get_bone_rest(_b[ClipSteps.LEGS[f][0]]).origin
	hip.y += _drop
	var here := inv * ((_lock[f] as Vector3) - vel * 0.05)
	var y := atan2(_skel.global_basis.z.x, _skel.global_basis.z.z)
	var an := _ankle(f, here, _yaw[f] - y, 0.95)
	return hip.distance_to(an) > _len[f] * 0.995 and hip.distance_to(_ankle(f, here, _yaw[f] - y, 0.0)) > _len[f] * 0.995


## Щиколотка (по модели), когда подушечка стопы в at (на земле), стопа повёрнута на yaw, пятка поднята на heel.
func _ankle(f: int, at: Vector3, yaw: float, heel: float) -> Vector3:
	var toe: Vector3 = _rest[ClipSteps.LEGS[f][3]].origin
	return at + Vector3.UP * toe.y + _foot_turn(f, yaw, heel) * ((_rest[ClipSteps.LEGS[f][2]] as Transform3D).origin - toe)


func _foot_turn(f: int, yaw: float, heel: float) -> Quaternion:
	var d: Vector3 = _rest[ClipSteps.LEGS[f][3]].origin - _rest[ClipSteps.LEGS[f][2]].origin
	d.y = 0.0
	return Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.UP.cross(d.normalized()), heel)


func _place(f: int, hips: Transform3D, pose: Array, at: Vector3, yaw: float) -> void:
	var n: Array = ClipSteps.LEGS[f]
	var hb := hips.basis.orthonormalized().get_rotation_quaternion()
	var hip := hips * _skel.get_bone_rest(_b[n[0]]).origin
	var long: float = _len[f] * 0.997
	var heel: float = _heel[f]
	if hip.distance_to(_ankle(f, at, yaw, heel)) > long:
		# Не достаёт — поднимается на носок, ровно насколько надо
		var a := heel
		var b := maxf(heel, 0.7 if foot_state[f] == Foot.SWING else 1.2)
		for i in 8:
			heel = (a + b) * 0.5
			if hip.distance_to(_ankle(f, at, yaw, heel)) > long:
				a = heel
			else:
				b = heel
		if foot_state[f] != Foot.SWING:
			_heel[f] = heel
			_heel_v[f] = maxf(_heel_v[f], 0.0)
	heel = move_toward(_shown[f], heel, 9.0 * _dt) if _ready_now else heel
	_shown[f] = heel
	var ankle := _ankle(f, at, yaw, heel)
	# Колено — куда в клипе и куда смотрит стопа
	var bend: Vector3 = (pose[1] as Vector3) - ((pose[0] as Vector3) + (pose[2] as Vector3)) * 0.5
	var face := Vector3(sin(yaw * 0.6), 0.0, cos(yaw * 0.6))
	var pole := face * 0.12 + Vector3(bend.x * 0.4, bend.y * 0.3, maxf(bend.z, 0.0))
	_pole[f] = pole if not _ready_now else (_pole[f] as Vector3).lerp(pole, 0.25)
	var l1 := _skel.get_bone_rest(_b[n[1]]).origin.length()
	var l2 := _skel.get_bone_rest(_b[n[2]]).origin.length()
	var line := ankle - hip
	var d := clampf(line.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.0005)
	line = line.normalized()
	var out := ((_pole[f] as Vector3) - line * (_pole[f] as Vector3).dot(line)).normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := hip + (line * ca + out * sqrt(1.0 - ca * ca)) * l1
	var foot := hip + line * d
	# Повороты: бедро и голень — от клипа по кратчайшей дуге, стопа — от позы покоя
	var up_p := _skel.get_bone_pose_rotation(_b[n[0]])
	var lo_p := _skel.get_bone_pose_rotation(_b[n[1]])
	var ft_p := _skel.get_bone_pose_rotation(_b[n[2]])
	var to_p := _skel.get_bone_pose_rotation(_b[n[3]])
	var up := hb * up_p
	up = Arc.arc(up * _skel.get_bone_rest(_b[n[1]]).origin, knee - hip) * up
	var lo := up * lo_p
	lo = Arc.arc(lo * _skel.get_bone_rest(_b[n[2]]).origin, foot - knee) * lo
	# Бедро и голень крутятся не быстрее SWING_TURN и без рывков
	if _ready_now:
		var free := 1.17 if foot_state[f] == Foot.DOWN and moving else 1.0
		var a := ease_turn(_leg_q[f][0], up, _leg_v[f][0], SWING_TURN, _dt, free)
		var b := ease_turn(_leg_q[f][1], lo, _leg_v[f][1], SWING_TURN, _dt, free)
		up = a[0]
		lo = b[0]
		_leg_v[f] = [a[1], b[1]]
	_leg_q[f] = [up, lo]
	var ft := _foot_turn(f, yaw, heel) * (_rest[n[2]] as Transform3D).basis.get_rotation_quaternion()
	var to := _foot_turn(f, yaw, minf(heel, 0.0) if foot_state[f] != Foot.SWING else heel * 0.5) * (_rest[n[3]] as Transform3D).basis.get_rotation_quaternion()
	_skel.set_bone_pose_rotation(_b[n[0]], up_p.slerp((hb.inverse() * up).normalized(), weight))
	_skel.set_bone_pose_rotation(_b[n[1]], lo_p.slerp((up.inverse() * lo).normalized(), weight))
	_skel.set_bone_pose_rotation(_b[n[2]], ft_p.slerp((lo.inverse() * ft).normalized(), weight))
	_skel.set_bone_pose_rotation(_b[n[3]], to_p.slerp((ft.inverse() * to).normalized(), weight))


## Поворот от from к to: ось × угол, рад.
static func turn_step(from: Quaternion, to: Quaternion) -> Vector3:
	var d := (to * from.inverse()).normalized()
	if d.w < 0.0:
		d = -d
	var s := Vector3(d.x, d.y, d.z)
	var l := s.length()
	return s * (2.0 * atan2(l, d.w) / l) if l > 1e-6 else Vector3.ZERO


## Сустав поворачивается к to не быстрее most (рад/с) и не рывком: шаг за кадр меняется не больше чем на TURN_JERK.
## was — шаг прошлого кадра, free — во сколько раз рывок может быть больше. Возвращает [поворот, шаг].
static func ease_turn(from: Quaternion, to: Quaternion, was: Vector3, most: float, dt: float, free := 1.0) -> Array:
	var want := turn_step(from, to)
	var step := (was + (want - was).limit_length(TURN_JERK * free * dt * dt)).limit_length(most * dt)
	var a := step.length()
	return [(Quaternion(step / a, a) * from).normalized() if a > 1e-6 else from, step]


## Для подола туники: где ноги и как повёрнуты.
func _collect_legs() -> void:
	for f in 2:
		var pts := PackedVector3Array()
		for i in 4:
			var n: String = ClipSteps.LEGS[f][i]
			var g := _skel.get_bone_global_pose(_b[n])
			pts.append(g.origin)
			if i < 2:
				var r: Transform3D = _rest[n]
				var b := g.basis.orthonormalized() * r.basis.orthonormalized().inverse()
				thigh[f][i] = Transform3D(b, g.origin - b * r.origin)
		points[f] = pts


## Поворот по кратчайшей дуге.
class Arc:
	static func arc(a: Vector3, b: Vector3) -> Quaternion:
		var x := a.normalized()
		var y := b.normalized()
		if x.dot(y) > 0.999999:
			return Quaternion()
		if x.dot(y) < -0.9999:
			return Quaternion(x.cross(Vector3.UP).normalized(), PI)
		return Quaternion(x, y)
