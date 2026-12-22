extends SceneTree
## Ангел (этап 6, часть 1): PART=eye|touch|chase|lost|body <godot> --headless --fixed-fps 60 --path . -s tools/tests/angel_check.gd
## Без PART — всё подряд (дольше минуты; части можно запускать одновременно).
## Закрытый глаз не убивает; открытый в упор убивает; Пробел, стена и взгляд в сторону спасают; касание убивает
## (и с ладонью на глазах тоже); от бегущего отстаёт, идущего догоняет; в коридоре не застревает; зону не покидает;
## тело: замирает, заметив; суставы не прыгают; хвост не под полом; звук маха совпадает с махом;
## теряет героя — возвращается в дрейф; дверь спасает; пробуждение — у начала коридора.
var lvl
var a
var p
var gs
var aw
var fails := 0
var chase: float
var drift: float
var hero := Vector3(0, 0.05, -18)


func _initialize() -> void:
	_run.call_deferred()


func _ok(name: String, good: bool, note := "") -> void:
	if not good:
		fails += 1
	print("%s  %s  %s" % ["OK  " if good else "FAIL", name, note])


func _wait(sec: float, until := Callable()) -> float:
	var t := 0.0
	while t < sec:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if until.is_valid() and until.call():
			break
	return t


func _keys(list: Array) -> void:
	for k in ["move_forward", "move_back", "move_left", "move_right", "run", "kneel"]:
		if k in list:
			Input.action_press(k)
		else:
			Input.action_release(k)


## Ангел на месте at, стоит; глаз eye держится, герой в hero смотрит на него (или в сторону turn).
func _stand(hero: Vector3, at: Vector3, eye: int, turn := 0.0) -> void:
	_keys([])
	await _awake()
	a.reset()
	a.global_position = at
	a.drift_speed = 0.0
	a.chase_speed = 0.0
	a.set_eye(eye)
	a._eye_t = 100.0
	p.teleport(hero, 0.0)
	await physics_frame
	var aim: Vector2 = p.look_at_angles(a.eye_point())
	p.set_look(aim.x + turn, aim.y)


func _awake() -> void:
	while aw.busy or lvl.veil.busy or p.locked:
		await physics_frame


func _died() -> bool:
	return lvl.veil.busy or aw.busy


func _run() -> void:
	seed(7)
	gs = root.get_node("GameState")
	aw = root.get_node("Awaken")
	lvl = load("res://scenes/levels/test_angel.tscn").instantiate()
	root.add_child(lvl)
	paused = false
	a = lvl.angel
	p = lvl.get_node("Player")
	await _wait(0.5)
	lvl.set_physics_process(false)
	chase = a.chase_speed
	drift = a.drift_speed
	var part := OS.get_environment("PART")
	for name in ["eye", "touch", "chase", "lost", "body"]:
		if part == "" or part == name:
			await call("_check_" + name)
	_keys([])
	print("ИТОГ %s: %s" % [part, "всё в порядке" if fails == 0 else "нарушений %d" % fails])
	quit(1 if fails else 0)


func _check_eye() -> void:
	await _stand(hero, Vector3(0, 0, -21.5), 0)
	await _wait(4.0)
	_ok("закрытый глаз не убивает", not _died() and a.blind == 0.0)
	await _stand(hero, Vector3(0, 0, -21.5), 1)
	await _wait(1.6)
	_ok("предупреждение не жжёт", a.blind == 0.0)
	await _stand(hero, Vector3(0, 0, -21.5), 2)
	var t := await _wait(3.0, _died)
	_ok("открытый глаз в упор убивает", _died() and t > 0.6 and t < 1.1, "за %.2f с" % t)
	await _stand(hero, Vector3(0, 0, -21.5), 2)
	_keys(["kneel"])
	# Ладонь ложится за 0,1–0,2 с: что успело выжечь, должно спасть
	await _wait(3.0)
	_ok("Пробел спасает", not _died() and a.blind == 0.0)
	await _stand(hero, Vector3(0, 0, -21.5), 2, deg_to_rad(60))
	await _wait(3.0)
	_ok("взгляд в сторону спасает", not _died() and a.blind == 0.0)
	await _stand(hero, Vector3(0, 0, -21.5), 2, PI)
	await _wait(3.0)
	_ok("спиной к нему — жив", not _died() and a.blind == 0.0)
	await _stand(Vector3(4.2, 0.05, -39.8), Vector3(0, 0, -36.5), 2)
	await _wait(2.0)
	_ok("стена спасает", not _died() and a.blind == 0.0, "глаз виден: %s" % a.eye_in_view())
	await _stand(hero, Vector3(0, 0, -21.5), 2)
	await _wait(0.45)
	var peak: float = a.blind
	p.set_look(PI, 0.0)
	await _wait(2.0)
	_ok("отвёл взгляд — шкала спала", peak > 0.3 and not _died() and a.blind == 0.0, "была %.2f" % peak)
	a.player = p
	await _stand(hero, Vector3(0, 0, -21.5), 2)
	a._yaw = 0.0
	a.turn_rate_chase = 0.0
	a.turn_rate_drift = 0.0
	a._yaw = PI
	t = await _wait(3.0, _died)
	_ok("и со спины ангела глаз убивает", _died(), "за %.2f с" % t)
	a.turn_rate_chase = 4.2
	a.turn_rate_drift = 1.4


func _check_touch() -> void:
	await _stand(hero, Vector3(0, 0, -21.5), 0)
	a.chase_speed = chase
	a.drift_speed = drift
	var t := await _wait(6.0, _died)
	_ok("касание убивает", _died(), "за %.1f с" % t)
	var wakes: int = gs.wakes
	lvl._in_corridor = true
	await _awake()
	_ok("очнулся у начала коридора", gs.wakes > wakes and p.global_position.distance_to(lvl.D.CORRIDOR_START) < 1.0, str(p.global_position))
	# Дрейф: зажать Пробел и пятиться — всё равно догоняет
	a.chase_area.clear()
	await _stand(hero, Vector3(0, 0, -22.0), 0)
	a.drift_speed = drift
	_keys(["kneel", "move_back"])
	t = await _wait(30.0, _died)
	_ok("зажал Пробел и пятится — дрейф догнал", _died(), "за %.1f с" % t)
	a.chase_area = lvl._boxes(lvl.D.CHASE_AREA)


## Погоня по прямой: бегом отрывается, шагом — нет; весь коридор без остановок.
func _check_chase() -> void:
	var t := 0.0
	for run in [true, false]:
		await _stand(Vector3(0, 0.05, -14.0), Vector3(0, 0, -9.0), 0)
		a.chase_speed = chase
		a.drift_speed = drift
		a.start_chase()
		await _wait(a.notice_time + a.rear_time)
		p.set_look(0.0, 0.0)
		var d0: float = p.global_position.distance_to(a.global_position)
		_keys(["move_forward", "run"] if run else ["move_forward"])
		t = await _wait(3.5 if run else 9.0, _died)
		var d1: float = p.global_position.distance_to(a.global_position)
		_ok("бегом отрывается" if run else "шагом догоняет", not _died() and d1 > d0 if run else _died(),
			"%.1f → %.1f м за %.1f с" % [d0, d1, t])

	await _stand(Vector3(11, 0.05, -49.0), Vector3(0, 0, -11.0), 0)
	a.chase_speed = chase
	a.drift_speed = drift
	a.start_chase()
	a.target = p.global_position
	var still := 0.0
	var worst := 0.0
	var out := false
	t = 0.0
	while not _died() and t < 40.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		a.target = p.global_position
		still = still + 1.0 / 60.0 if Vector2(a.velocity.x, a.velocity.z).length() < 0.5 else 0.0
		worst = maxf(worst, still)
		out = out or not a._inside(a.zone, a.global_position)
	_ok("прошёл весь коридор", _died() and worst < 1.2, "за %.1f с, стоял не дольше %.1f с" % [t, worst])
	_ok("зону не покинул", not out)


## Потерял: к последнему месту, потом дрейф; шум; дверь.
func _check_lost() -> void:
	var t := 0.0
	await _stand(Vector3(0, 0.05, -20), Vector3(0, 0, -11.0), 0)
	a.chase_speed = chase
	a.drift_speed = drift
	a.start_chase()
	await _wait(0.8)
	p.teleport(Vector3(4.2, 0.05, -40.2), PI)
	var last: Vector3 = a.target
	var reached := 99.0
	t = 0.0
	while a.mode == 1 and t < 20.0:
		await physics_frame
		t += 1.0 / 60.0
		reached = minf(reached, Vector2(a.global_position.x - last.x, a.global_position.z - last.z).length())
	_ok("потерял — слетал к последнему месту и в дрейф", a.mode == 0 and reached < 1.2, "за %.1f с, ближе всего %.1f м" % [t, reached])
	# Шум из-за угла зовёт
	root.get_node("NoiseSystem").make_noise(Vector3(0, 0, -30), 25.0, "test", null)
	await _wait(0.1)
	_ok("летит на шум", a.target.distance_to(Vector3(0, 0, -30)) < 0.6, str(a.target))

	# Дверь
	await _stand(Vector3(11, 0.05, -49.6), Vector3(11, 0, -43.0), 0)
	lvl.set_physics_process(true)
	a.chase_speed = chase
	a.start_chase()
	p.set_look(0.0, 0.0)
	_keys(["move_forward", "run"])
	await _wait(1.0)
	_keys([])
	await _wait(8.0)
	_ok("дверь захлопнулась и спасла", lvl.saved and not _died(), "ангел в %.1f м, режим %d" % [
		a.global_position.distance_to(p.global_position), a.mode])


## Самый большой поворот сустава большого крыла за кадр, град. Рывок и бросок резкие нарочно — их не считаем.
var _was: Array = []
func _joint_step() -> float:
	var now: Array = []
	var worst := 0.0
	for i in 2:
		for b in 5:
			now.append((a._rig._wing[i] as Skeleton3D).get_bone_pose_rotation(b))
	for k in now.size():
		if _was.size() == now.size():
			worst = maxf(worst, rad_to_deg((now[k] as Quaternion).angle_to(_was[k])))
	_was = now
	return worst


func _check_body() -> void:
	var rig = a._rig
	var beats: Array = []
	var late: Array = []
	var clock := [0.0]
	rig.beat.connect(func(i: int, chasing: bool) -> void: beats.append([i, clock[0] + a.beat_lead(chasing), chasing]))
	var step := 0.0
	var low := 9.0
	var on_floor := 0
	var phase := [0.0, 0.0]
	var speeds: Array = []
	# Заметил: полсекунды крылья стоят как вкопанные
	await _stand(Vector3(0, 0.05, -14), Vector3(0, 0, -34.0), 0)
	a.set_physics_process(true)
	# Пока стоял, уже заметил: забыть, отвернуть и заметить заново
	a.player = null
	a.hold(true)
	a._frozen = 0.0
	a._yaw = 1.2
	await _wait(0.6)
	a.hold(false)
	a._yaw = 1.2
	a.player = p
	a._unseen = 99.0
	a.chase_speed = chase
	a.start_chase()
	await process_frame
	_joint_step()
	var moved := 0.0
	while a.frozen_for() < a.notice_time - 0.05:
		await process_frame
		moved = maxf(moved, _joint_step())
	var aim: float = absf(wrapf(a._yaw + rig._look.x, -PI, PI))
	_ok("заметил: крылья стоят, диск повёрнут к герою", a.frozen() and moved < 0.1 and aim < 0.15, "крыло %.2f°, диск мимо на %.2f рад" % [moved, aim])
	# Погоня, предупреждение, открытый глаз, закрылся, снова дрейф — без прыжков
	p.set_look(PI, 0.0)
	var t := 0.0
	var state := -1
	rig._twitch_t = 99.0
	while t < 22.0:
		await process_frame
		t += 1.0 / 60.0
		clock[0] = t
		var want := 0 if t < 3.0 else (1 if t < 4.8 else (2 if t < 6.5 else 0))
		if want != state:
			state = want
			a.set_eye(want)
			a._eye_t = 99.0
		if t > 9.0 and a.mode == 1:
			a.chase_area.clear()
			a._set_mode(0)
			a.drift_speed = drift
		if a.global_position.distance_to(p.global_position) < 6.0:
			p.teleport(Vector3(0, 0.05, -14.0 if a.global_position.z < -22.0 else -34.0), p.rotation.y)
			a.global_position = Vector3(0, 0, -34.0 if a.global_position.z < -22.0 else -14.0) \
				if a.global_position.distance_to(p.global_position) < 6.0 else a.global_position
		step = maxf(step, _joint_step())
		if t < 3.0 and t > 1.2:
			speeds.append(Vector2(a.velocity.x, a.velocity.z).length())
		for q: Vector3 in rig.tail_points():
			low = minf(low, q.y)
		on_floor += int(rig.tail_points().size() == 7 and (rig.tail_points() as PackedVector3Array)[6].y < 0.12 and a.mode == 0)
		for i in 2:
			var now: float = rig._phase[i]
			if phase[i] < 0.19 and now >= 0.19 and now < 0.4:
				for k in beats.size():
					if beats[k][0] == i:
						late.append(absf(beats[k][1] - t))
						beats.remove_at(k)
						break
			phase[i] = now
	_ok("суставы не прыгают", step < 14.0, "не больше %.1f° за кадр" % step)
	_ok("хвост не под полом и ложится на него", low >= 0.049 and on_floor > 60, "ниже всего %.3f м, лежит %d кадров" % [low, on_floor])
	late.sort()
	_ok("звук маха — вместе с махом", late.size() >= 6 and late[late.size() * 9 / 10] < 0.06, "%d махов, 90 %% не дальше %.3f с" % [
		late.size(), late[late.size() * 9 / 10] if late.size() else 9.0])
	speeds.sort()
	_ok("скорость погони пульсирует", speeds[-1] - speeds[0] > 0.4, "%.2f…%.2f м/с" % [speeds[0], speeds[-1]])
	# Рывок: одно крыло срывается и замирает, второе плывёт
	await _stand(Vector3(0, 0.05, -14), Vector3(0, 0, -34.0), 0)
	a.hold(true)
	await _wait(1.0)
	_joint_step()
	rig.twitch(0)
	await _wait(0.15)
	_ok("рывок крыла", _joint_step() > 12.0)
	var a0: Quaternion = rig._wing[0].get_bone_pose_rotation(1)
	var b0: Quaternion = rig._wing[1].get_bone_pose_rotation(0)
	await _wait(0.2)
	_ok("и замирает", rad_to_deg(a0.angle_to(rig._wing[0].get_bone_pose_rotation(1))) < 4.0
		and rad_to_deg(b0.angle_to(rig._wing[1].get_bone_pose_rotation(0))) > 0.5)
