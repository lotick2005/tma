class_name ClipSteps
extends RefCounted
## Разбор мокап-клипа для святых и героя: где у клипа пол (модели ниже исходных скелетов — ступни висели в воздухе на 7–8 см),
## когда какая ступня стоит, насколько клип задирает носок. Считается один раз на пару «модель + клип».

const SAMPLES := 48
const LEGS := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes"],
	["RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]]

## Пол клипа над нулём модели, м; у клипов с коленями — свой на каждый отсчёт (floor_at).
var ground := 0.0
var _low := PackedFloat32Array()
## contact[ступня][отсчёт] — стоит ли (для клипов на месте — всегда).
var contact := [[], []]
## Середина шага вперёд-назад относительно таза (по модели, +Z — вперёд) и постоянный наклон стопы клипа, рад.
var middle := 0.0
var flat := [0.0, 0.0]
var loop_speed := 0.0
## Стоит на ступнях (не на коленях) — ноги ведёт IK.
var standing := true
var length := 1.0
## Куда идут в клипе (по модели: x — влево, y — вперёд).
var travel := Vector2(0.0, 1.0)

static var _cache := {}


## dir — куда идут в клипе (по модели: x — влево, y — вперёд); у героя есть шаги вбок и назад (HeroLegs).
static func of(skel: Skeleton3D, model: String, clip: String, dir := Vector2(0.0, 1.0)) -> ClipSteps:
	var key := model + ":" + clip
	if not _cache.has(key):
		var c := ClipSteps.new()
		c.travel = dir
		c._scan(skel, clip)
		_cache[key] = c
	return _cache[key]


## Наклон стопы (рад, + — пятка выше носка) относительно позы покоя.
static func pitch(foot: Vector3, toes: Vector3, rest_drop: float) -> float:
	var d := foot - toes
	return atan2(d.y, Vector2(d.x, d.z).length()) - rest_drop


func phase_index(t: float) -> int:
	return int(fposmod(t / length, 1.0) * SAMPLES) % SAMPLES


## Через сколько секунд клипа ступня foot встанет (0 — уже стоит; next — нынешнюю опору пропустить).
func until_contact(foot: int, phase: int, next := false) -> float:
	for i in SAMPLES * 2:
		if next:
			next = contact[foot][(phase + i) % SAMPLES]
		elif contact[foot][(phase + i) % SAMPLES]:
			return length * i / SAMPLES
	return 0.0


func floor_at(t: float) -> float:
	if standing:
		return ground
	var x := clampf(t / length, 0.0, 1.0) * (SAMPLES - 1)
	var i := mini(int(x), SAMPLES - 2)
	return lerpf(_low[i], _low[i + 1], x - i)


## Время клипа, с которого ступня foot вот-вот оторвётся (идти начинает она).
func lift_time(foot: int) -> float:
	for i in SAMPLES:
		if contact[foot][i] and not contact[foot][(i + 1) % SAMPLES]:
			return length * i / SAMPLES
	return 0.0


func _scan(skel: Skeleton3D, clip: String) -> void:
	var a := Anims.library().get_animation(clip)
	length = maxf(a.length, 0.01)
	loop_speed = Anims.speed(clip)
	var hips := skel.find_bone("Hips")
	var hip_pos := a.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	var hip_rot := a.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_ROTATION_3D)
	var foot := [PackedVector3Array(), PackedVector3Array()]
	var toes := [PackedVector3Array(), PackedVector3Array()]
	var rest_foot := [0.0, 0.0]
	var rest_toes := [0.0, 0.0]
	var drop := [0.0, 0.0]
	var knee_low := INF
	var knees := PackedFloat32Array()
	for f in 2:
		var rf := skel.get_bone_global_rest(skel.find_bone(LEGS[f][2])).origin
		var rt := skel.get_bone_global_rest(skel.find_bone(LEGS[f][3])).origin
		rest_foot[f] = rf.y
		rest_toes[f] = rt.y
		drop[f] = pitch(rf, rt, 0.0)
	for i in SAMPLES:
		var t := length * i / (SAMPLES if a.loop_mode != Animation.LOOP_NONE else SAMPLES - 1)
		knees.append(INF)
		var h := skel.get_bone_rest(hips)
		if hip_pos >= 0:
			h.origin = a.position_track_interpolate(hip_pos, t) * skel.motion_scale
		if hip_rot >= 0:
			h.basis = Basis(a.rotation_track_interpolate(hip_rot, t))
		for f in 2:
			var g := h
			for b in 4:
				var bone := skel.find_bone(LEGS[f][b])
				var l := skel.get_bone_rest(bone)
				var tr := a.find_track(NodePath("%GeneralSkeleton:" + LEGS[f][b]), Animation.TYPE_ROTATION_3D)
				if tr >= 0:
					l.basis = Basis(a.rotation_track_interpolate(tr, t))
				g = g * l
				if b == 1:
					knees[i] = minf(knees[i], g.origin.y)
					knee_low = minf(knee_low, g.origin.y)
				elif b == 2:
					foot[f].append(g.origin)
				elif b == 3:
					toes[f].append(g.origin)
	standing = knee_low > 0.3
	ground = INF
	for f in 2:
		for i in SAMPLES:
			ground = minf(ground, minf(foot[f][i].y - rest_foot[f], toes[f][i].y - rest_toes[f]))
	if not standing:
		# На коленях: ниже всего колено (толщина ноги — 6 см), носок или пятка
		for i in SAMPLES:
			var y := knees[i] - 0.06
			for f in 2:
				y = minf(y, minf(toes[f][i].y - rest_toes[f], foot[f][i].y - 0.05))
			_low.append(y)
	var lo := INF
	var hi := -INF
	for f in 2:
		var c := []
		var tilt := 0.0
		var n := 0
		for i in SAMPLES:
			var on := true
			if loop_speed > 0.0:
				var p0: Vector3 = toes[f][(i + SAMPLES - 1) % SAMPLES]
				var p1: Vector3 = toes[f][(i + 1) % SAMPLES]
				var back := ((p0.z - p1.z) * travel.y + (p0.x - p1.x) * travel.x) * SAMPLES / (2.0 * length)
				on = back > loop_speed * 0.35 and toes[f][i].y - rest_toes[f] - ground < 0.075
			c.append(on)
			if on:
				tilt += pitch(foot[f][i], toes[f][i], drop[f])
				n += 1
			lo = minf(lo, toes[f][i].z)
			hi = maxf(hi, toes[f][i].z)
		# Одиночные выпадения — шум записи
		for i in SAMPLES:
			if c[i - 1] == c[(i + 1) % SAMPLES] and c[i] != c[i - 1]:
				c[i] = c[i - 1]
		contact[f] = c
		flat[f] = tilt / n if n > 0 else 0.0
	middle = (lo + hi) * 0.5
