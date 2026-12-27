extends SceneTree
## Прорыв — концовка уровня 1 (этап 8, часть 1; scripts/breakout.gd).
## Запуск: <godot> --headless --path . --fixed-fps 60 -s tools/tests/breakout_check.gd
##  1. конец у ворот в полной игре: после креста управление вернулось, чекпойнт breakout, погоня идёт;
##  2. бот бежит: растаскивает завал, протискивается, проходит всю тропу и не пойман;
##  3. бот стоит у завала — пойман, очнулся у breakout, завал и святые на местах, погоня снова, сцена с крестом — нет;
##     две поимки подряд — святые выходят с форой;
##  4. бот встал на тропе — пойман (или накрыло обвалом); после этого концовка проходится;
##  5. сборка itch (Breakout.force = 0): тропы нет, после креста — «Конец демо».
## ONLY=run|stand|trail|itch — одна часть. Итог — «ПРОРЫВ: ошибок N» (должно быть 0).

const D := preload("res://data/level_1_western_street.gd")

var _lvl
var _pl
var _bo
var _gs
var _aw
var _bad := 0
var _ended := false
## Бот стоит, пока true (кадры: остановился за мостками и обернулся).
var _halt := false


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


func _click() -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(1)
	var u := InputEventAction.new()
	u.action = "interact"
	Input.parse_input_event(u)


func _look(at: Vector3) -> void:
	var a: Vector2 = _pl.look_at_angles(at)
	_pl.set_look(a.x, a.y * 0.3)


## Подойти к воротам и дождаться погони (или «Конец демо»).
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


func _wait_run(limit := 2400) -> bool:
	for i in limit:
		await physics_frame
		if _bo.phase == _bo.Phase.RUN and not _pl.locked:
			return true
	return false


## Бот бежит: к завалу, три рывка, тропа. stop_at — встать на тропе на этой отметке (м). Возвращает итог.
func _sprint(stop_at := INF, log := false) -> String:
	_ended = false
	var id: int = _bo.catches
	var t := 0.0
	var last := -1
	var near := INF
	while t < 90.0:
		await physics_frame
		t += 1.0 / 60.0
		if _ended:
			_release()
			return "конец"
		if _bo.catches > id or _aw.busy:
			_release()
			return "пойман"
		var gap: Vector3 = _lvl._gap_at
		if _bo.phase == _bo.Phase.RUN:
			var to := gap - (_pl.global_position as Vector3)
			_look(gap + Vector3.UP)
			_press("run", true)
			_press("move_forward", not _bo._near_gap() and not _pl.pinned)
			if _bo._near_gap() and not _bo._busy_pull:
				await _click()
			if to.length() < 1.0 and not _bo._near_gap() and _bo.pulls < 3 and not _pl.pinned:
				_press("move_forward", false)
		elif _bo.phase == _bo.Phase.TRAIL:
			var s: float = _bo.hero_s
			if s >= stop_at or _halt:
				_release()
				continue
			var side := 0.0
			if _bo._faller_t >= 0.0 and s < _bo._faller_s + 1.0:
				side = -signf(_bo._faller_side) * 1.0
			# Дёрнули из расселины — голова не его
			if not _pl.pinned:
				_look(_bo.trail.point(s + 2.4, side) + Vector3.UP * 1.5)
			_press("run", true)
			_press("move_forward", true)
			var gap_now := INF
			for i in 3:
				if _bo.chasers[i].visible and not _bo._broken:
					gap_now = minf(gap_now, s - float(_bo.chaser_s[i]))
			near = minf(near, gap_now)
			var every := 0.2 if OS.has_environment("VERBOSE") else 5.0
			if log and int((s if every > 1.0 else t) / every) != last:
				last = int((s if every > 1.0 else t) / every)
				if every < 1.0:
					for c in _pl.get_slide_collision_count():
						var k = _pl.get_slide_collision(c)
						print("        hit %s %s n %s" % [k.get_collider().get_path(), k.get_position(), k.get_normal()])
					print("      %s v %.1f lock %s pin %s drive %s hold %.2f slow %.2f" % [_pl.global_position, _pl.velocity.length(), _pl.locked, _pl.pinned, _pl.drive, _bo._hold, _bo._slow_t])
				print("    s %5.1f  t %5.1f  сзади %5.1f %5.1f %5.1f м  y %.2f" % [s, t, s - _bo.chaser_s[0], s - _bo.chaser_s[1], s - _bo.chaser_s[2], _pl.global_position.y])
	_release()
	return "время вышло (фаза %d, s %.1f, рывков %d, герой %s)" % [_bo.phase, _bo.hero_s, _bo.pulls, _pl.global_position]


func _wake() -> void:
	for i in 1500:
		await physics_frame
		if not _aw.busy and not _pl.locked:
			break
	await _frames(3)


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	_aw = root.get_node("/root/Awaken")
	var only := OS.get_environment("ONLY")
	if only != "itch":
		await _full(only)
	if only in ["", "itch"]:
		await _itch()
	print("ПРОРЫВ: ошибок %d" % _bad)
	quit(1 if _bad else 0)


func _full(only: String) -> void:
	await _load(1)
	print("── 1. Ворота: крест, тишина, погоня")
	await _to_gates()
	_check(_lvl._finished, "концовка у ворот началась")
	var ok := await _wait_run()
	_check(ok, "управление вернулось")
	_check(_gs.current_checkpoint == "breakout", "чекпойнт: %s" % _gs.current_checkpoint)
	var start: Vector3 = _bo.chasers[0].global_position
	print("    герой %s, до щели %.1f м, до святых %.1f м" % [_pl.global_position, _pl.global_position.distance_to(_lvl._gap_at), _pl.global_position.distance_to(start)])
	if only in ["", "run"]:
		print("── 2. Бот бежит")
		var stamina: float = _pl.stamina
		var res := await _sprint(INF, true)
		_check(res == "конец", "добежал до конца тропы: %s" % res)
		_check(_pl.stamina >= stamina - 0.01, "выносливость не тратится: %.2f → %.2f" % [stamina, _pl.stamina])
		_check(_bo.events.has("quake") and _bo.events.has("hands") and _bo.events.has("faller") and _bo.events.has("bridge") and _bo.events.has("collapse"),
			"пять событий: %s" % [_bo.events.keys()])
		_check(_bo._broken and not _bo.chasers[0].visible, "мостки сломались под первым, он упал")
		_check(_bo.chasers[1].visible and _bo.chasers[2].visible, "двое стоят у края")
		if only == "run":
			return
		await _frames(120)
		var black: Node = get_first_node_in_group("travel_black")
		_check(black != null, "чернота на экране")
		if black:
			black.queue_free()
		paused = false
		AudioServer.set_bus_mute(0, false)
		await _load(1)
		await _to_gates()
		await _wait_run()
	if only in ["", "stand"]:
		print("── 3. Бот стоит у ворот")
		var cross := [0]
		_lvl.child_entered_tree.connect(func(n: Node) -> void: if n.name == "DemoEnd": cross[0] += 1)
		for k in 2:
			var t := 0
			while _bo.catches == k and t < 2400:
				await physics_frame
				t += 1
			_check(_bo.catches == k + 1, "пойман через %.1f с" % (t / 60.0))
			await _wake()
			_check(_pl.global_position.distance_to(_gs.checkpoint_position) < 0.6, "очнулся у breakout")
			_check(_bo.phase == _bo.Phase.RUN and _bo.pulls == 0, "погоня снова, завал цел")
			_check((_bo.chasers[0].global_position as Vector3).distance_to(start) < 6.0 or not _bo.chasers[0].visible, "святые на старте")
		_check(_bo._wait > 2.0, "фора после двух поимок: %.1f с" % _bo._wait)
		_check(cross[0] == 0, "сцена с крестом не повторялась")
	if only in ["", "trail"]:
		for stop: float in [10.0, 33.0, 60.0]:
			print("── 4. Бот встал на тропе, s = %.0f" % stop)
			var res := await _sprint(stop)
			_check(res == "пойман", "итог: %s" % res)
			await _wake()
			_check(_bo.phase == _bo.Phase.RUN, "концовка снова запущена")
		var last := await _sprint()
		_check(last == "конец", "после поимок тропа проходится: %s" % last)
		await _frames(60)
		var black: Node = get_first_node_in_group("travel_black")
		if black:
			black.queue_free()
		paused = false
		AudioServer.set_bus_mute(0, false)


func _itch() -> void:
	print("── 5. Сборка itch: прежний финал")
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
