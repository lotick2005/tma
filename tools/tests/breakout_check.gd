extends SceneTree
## Прорыв — концовка уровня 1 (этап 8; scripts/breakout.gd): катсцена из глаз героя, игрок ничего не делает.
## Запуск: <godot> --headless --path . --fixed-fps 60 -s tools/tests/breakout_check.gd
##  1. у ворот в полной игре: после креста сцена начинается сама, управление не возвращается;
##  2. сцена доходит до конца без единого нажатия: завал разобран, все события, святые не бегут друг в друге, никто
##     нигде не застрял, вещи завала лежат на площади, а не в стене; в конце — чернота;
##  3. пауза посреди сцены её не ломает; «К воротам» — сцена с начала; пропуск (зажать E) — сразу чернота;
##  4. сборка itch (Breakout.force = 0): тропы нет, после креста — «Конец демо».
## ONLY=gates|run|skip|itch — одна часть. Итог — «ПРОРЫВ: ошибок N» (должно быть 0).

const D := preload("res://data/level_1_western_street.gd")

var _lvl
var _pl
var _bo
var _gs
var _aw
var _bad := 0
var _ended := false
var _free_frames := 0


func _initialize() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ок      " if ok else "  ОШИБКА  ") + what)
	if not ok:
		_bad += 1


func _load(force: int) -> void:
	(load("res://scripts/breakout.gd") as GDScript).force = force
	if _lvl:
		_lvl.queue_free()
		await _frames(3)
	_gs.reset_run()
	_gs.intro_done = true
	_gs.has_lamp = true
	_gs.lamp_out = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	await _frames(10)
	paused = false
	await _frames(40)
	_pl = _lvl.get_node("Player")
	_bo = _lvl.breakout()
	for sn in _lvl.saints():
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	_lvl._first_scene = true
	if _bo:
		_bo.finished.connect(func() -> void: _ended = true)


func _press(action: String, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


func _release() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		_press(a, false)


func _look(at: Vector3) -> void:
	var a: Vector2 = _pl.look_at_angles(at)
	_pl.set_look(a.x, a.y * 0.3)


## Подойти к воротам: начинается концовка.
func _to_gates() -> void:
	_lvl.debug_to_gate()
	await _frames(20)
	_look(_lvl._gate_point + Vector3.UP)
	_press("move_forward", true)
	for i in 600:
		await physics_frame
		if _lvl._finished:
			break
	_release()


## Сразу сцена прорыва, без креста (кадры, быстрые проверки).
func _start_scene() -> void:
	_ended = false
	_lvl.debug_to_gate()
	_lvl._finished = true
	_pl.teleport(_lvl._gate_point + Vector3(0.6, 0.1, 5.0), 0.0, 0.5)
	await _frames(10)
	await _bo.prewarm()
	_bo.begin()


## Дождаться конца сцены; сколько секунд шла (−1 — не кончилась за limit с).
func _watch_scene(limit := 60.0) -> float:
	var t := 0.0
	while not _ended:
		if t > limit:
			return -1.0
		await physics_frame
		t += 1.0 / 60.0
		if not _pl.locked and _bo.phase != _bo.Phase.IDLE:
			_free_frames += 1
	return t


## Снять черноту и загрузку уровня 2: дальше — следующая часть проверки.
func _clean() -> void:
	await _frames(40)
	var black: Node = get_first_node_in_group("travel_black")
	if black:
		black.remove_from_group("travel_black")
		black.queue_free()
	if current_scene:
		current_scene.queue_free()
		current_scene = null
	paused = false
	AudioServer.set_bus_mute(0, false)


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	_aw = root.get_node("/root/Awaken")
	var only := OS.get_environment("ONLY")
	if only in ["", "gates"]:
		await _gates()
	if only in ["", "run"]:
		await _through()
	if only in ["", "skip"]:
		await _skipping()
	if only in ["", "itch"]:
		await _itch()
	print("ПРОРЫВ: ошибок %d" % _bad)
	quit(1 if _bad else 0)


func _gates() -> void:
	print("── 1. Ворота: крест, тишина, сцена началась сама")
	await _load(1)
	await _to_gates()
	_check(_lvl._finished, "концовка у ворот началась")
	for i in 2400:
		await physics_frame
		if _bo.phase != _bo.Phase.IDLE:
			break
	_check(_bo.phase == _bo.Phase.TURN, "после креста — прорыв")
	await _frames(30)
	_check(_pl.locked and root.get_node("/root/Cutscenes").playing, "управление у сценария, полосы на экране")


func _through() -> void:
	print("── 2. Сцена идёт сама, без нажатий")
	await _load(1)
	_free_frames = 0
	var order := []
	_bo.phase_changed.connect(func(p: int) -> void: order.append(p))
	var gap: Vector3 = _lvl._gap_at
	await _start_scene()
	var t := await _watch_scene()
	var P = _bo.Phase
	_check(t > 0.0 and t < 50.0, "дошла до конца за %.1f с" % t)
	_check(order == [P.TURN, P.GAP, P.SQUEEZE, P.TRAIL, P.END], "части по порядку: %s" % [order])
	_check(_free_frames == 0, "управление не возвращалось: %d кадров" % _free_frames)
	for e: String in ["shoulder", "quake", "hands", "faller", "bridge", "collapse"]:
		_check(_bo.events.has(e), "событие: %s" % e)
	_check(_bo.closest > 0.85, "святые друг в друге не бегут: ближе всего %.2f м" % _bo.closest)
	_check(_bo.stuck == 0, "герой нигде не упёрся: %d" % _bo.stuck)
	_check(_bo._broken and not _bo.chasers[0].visible, "мостки сломались под первым, он упал")
	_check(_bo.chasers[1].visible and _bo.chasers[2].visible, "двое стоят у края")
	var inside := []
	for n: MeshInstance3D in _bo._home:
		var ab: AABB = n.global_transform * n.mesh.get_aabb()
		var wall := ab.position.z < gap.z + 0.55 and ab.position.x < gap.x - 0.98
		var rock := ab.end.x > gap.x + 1.05
		if wall or rock or ab.position.y < gap.y - 0.08:
			inside.append("%s %s" % [n.get_meta("kind", "?"), ab])
	_check(inside.is_empty(), "вещи завала не в стенах: %s" % [inside])
	_check(get_first_node_in_group("travel_black") != null, "чернота на экране")
	await _clean()


func _skipping() -> void:
	print("── 3. Пауза, «К воротам», пропуск")
	await _load(1)
	await _start_scene()
	await _frames(500)
	var s: float = _bo.hero_s
	var at: Vector3 = _pl.global_position
	paused = true
	for i in 90:
		await process_frame
	_check(_pl.global_position.distance_to(at) < 0.02, "на паузе сцена стоит")
	paused = false
	await _frames(120)
	_check(_pl.global_position.distance_to(at) > 0.2, "после паузы идёт дальше")
	root.get_node("/root/Cutscenes").abort()
	await _frames(4)
	await _start_scene()
	await _frames(200)
	_check(_bo.phase == _bo.Phase.TURN and not _bo._home.keys().any(func(n: Node3D) -> bool: return not n.transform.is_equal_approx(_bo._home[n])),
		"«К воротам» — с начала, завал цел")
	root.get_node("/root/Cutscenes").skip()
	await _frames(6)
	_check(_ended, "пропуск — сцена кончилась сразу")
	_check(get_first_node_in_group("travel_black") != null, "пропуск — чернота на экране")
	await _clean()


func _itch() -> void:
	print("── 4. Сборка itch: прежний финал")
	await _load(0)
	_check(_bo == null, "прорыва нет")
	_check(_lvl._trail == null, "тропы дальше ступеней нет")
	await _to_gates()
	var end: Node = null
	for i in 2400:
		await process_frame
		end = _lvl.get_node_or_null("DemoEnd")
		if end and end._can_restart:
			break
	_check(end != null and end._can_restart and paused, "чернота, титр, «В главное меню (ПКМ)»")
	if end:
		_check(end._sub.text == "Конец демо" and end._sub.modulate.a > 0.9, "«Конец демо» на экране")
	paused = false
	AudioServer.set_bus_mute(0, false)
