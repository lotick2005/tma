extends SceneTree
## Уровень 1: три ключа заставы — прохождение цепочки скриптом (CLAUDE.md §3, scripts/key_chain.gd).
## Запуск: <godot> --headless --path . --fixed-fps 60 -s tools/tests/key_chain_check.gd
## Шаги: решётка заперта и не пускает → ключ 1 у тела на рынке → кувшин с крестом разбит камнем, ключ 2 из черепков →
## лестница: взять, нести (скорость, без бега), поставить у обвала → подъём по лестнице → по балкам сгоревшего дома
## (полировка демо 12, только шагом) к мосткам → ключ 3 на крыше →
## засов изнутри не открыть, снаружи — открыть и пройти → три замка, решётка открыта, пройти → смерть: замки,
## лестница и засов на месте → конец демо у ворот Антонии.
## Ключи в кармане при смерти теряются (этап «меню демо»): смерть с ключом 1 → он снова у тела; смерть с ключами 1–2 →
## оба на местах, кувшин с крестом снова цел; один замок снят и смерть → замок цел (снят), ключи 2–3 снова на местах.
## Итог — строка «ЦЕПОЧКА: ошибок N» (должно быть 0).

const D := preload("res://data/level_1_western_street.gd")

var _lvl: Node
var _pl
var _kc
var _gs
var _bad := 0


func _initialize() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ок      " if ok else "  ОШИБКА  ") + what)
	if not ok:
		_bad += 1


func _cell(c: int, r: int) -> Vector3:
	return _lvl.cell_point(c, r)


## Поставить героя и посмотреть на точку.
func _put(at: Vector3, look_at: Vector3) -> void:
	_pl.teleport(at + Vector3.UP * 0.05, 0.0)
	await _frames(4)
	var a: Vector2 = _pl.look_at_angles(look_at)
	_pl.set_look(a.x, a.y)
	await _frames(2)


## Держать клавишу движения sec секунд.
func _hold(action: String, sec: float, run := false) -> void:
	Input.action_press(action)
	if run:
		Input.action_press("run")
	await _frames(int(sec * 60.0))
	Input.action_release(action)
	if run:
		Input.action_release("run")
	await _frames(2)


## Поймали (святой): ждать, пока герой очнётся у чекпойнта.
func _die() -> void:
	var aw = root.get_node("/root/Awaken")
	for sn in _lvl.saints():
		sn.process_mode = Node.PROCESS_MODE_INHERIT
	aw.caught_by_saint(_lvl.saints()[0], _pl)
	await _frames(60)
	while aw.busy or _pl.locked:
		await physics_frame
	for sn in _lvl.saints():
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)


func _jar():
	for p in _lvl.get_node("PhysProps").bodies:
		if is_instance_valid(p) and p.kind == "jar_marked":
			return p
	return null


## Разбить кувшин с крестом камнем.
func _break_jar() -> void:
	var phys = _lvl.get_node("PhysProps")
	var jar = _jar()
	if jar == null:
		return
	var from: Vector3 = jar.global_position + Vector3(2.5, 1.2, 0.3)
	await _put(from + Vector3(0.6, -1.2, 0.0), jar.global_position)
	var st = phys.spawn("stone_throw", from, 0.0, false)
	print("    тел с физикой: %d" % phys.bodies.size())
	var to: Vector3 = jar.global_position + Vector3.UP * 0.35 - from
	st.launch(to.normalized() * 9.0 + Vector3.UP * 0.6, Vector3.ZERO)
	for k in 9:
		await _frames(10)


func _take(i: int) -> void:
	var k: Node3D = _kc._key_nodes[i]
	if k:
		await _put(k.global_position + Vector3(1.2, 0.0, 0.0), k.global_position)
		_kc.interact()
		await _frames(30)


func _run() -> void:
	await process_frame
	_gs = root.get_node("/root/GameState")
	_gs.intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	await _frames(10)
	paused = false
	await _frames(60)
	_pl = _lvl.get_node("Player")
	_kc = _lvl.get("_keys")
	_gs.god_mode = false
	# Святые не мешают проверке механики (слух и поимка — отдельные тесты)
	for sn in _lvl.saints():
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	var kc: Dictionary = D.KEY_CHAIN
	var gate: Dictionary = kc.gate
	var gz: float = _kc._gate_z
	var gc := Vector3((_kc._gate_x.x + _kc._gate_x.y) * 0.5, _kc._gate_y + 1.1, gz)

	print("── 1. Застава заперта")
	await _put(_cell(gate.from + 1, gate.row + 1), gc)
	var t: Array = _kc._target()
	_check(not t.is_empty() and t[2] == "Заперто. Три замка.", "подсказка у решётки: %s" % [t])
	_kc.interact()
	await _put(_cell(gate.from + 1, gate.row + 1), gc + Vector3.DOWN * 0.6)
	await _hold("move_forward", 2.0)
	_check(_pl.global_position.z > gz, "сквозь решётку не пройти (z %.2f, решётка %.2f)" % [_pl.global_position.z, gz])

	print("── 2. Ключ 1 — у тела на рынке")
	var k0: Node3D = _kc._key_nodes[0]
	_check(k0 != null, "ключ у тела лежит")
	if k0:
		await _put(k0.global_position + Vector3(1.3, 0.0, 0.2), k0.global_position)
		t = _kc._target()
		_check(not t.is_empty() and t[0] == "key" and t[2] == "ПКМ — взять", "подсказка «ПКМ — взять»: %s" % [t])
		_kc.interact()
		await _frames(30)
	_check(_gs.keys == 1 and _gs.current_checkpoint == "key1", "ключей 1, чекпойнт key1 (%d, %s)" % [_gs.keys, _gs.current_checkpoint])
	print("── 2б. Смерть с ключом 1 в кармане")
	await _die()
	_check(_gs.keys == 0 and not _gs.keys_taken[0] and _kc._key_nodes[0] != null, "ключ 1 снова у тела, ключей 0 (%d)" % _gs.keys)
	_check(_gs.current_checkpoint == "key1", "очнулся у чекпойнта key1 (%s)" % _gs.current_checkpoint)
	await _take(0)
	_check(_gs.keys == 1, "ключ 1 снова взят (%d)" % _gs.keys)

	print("── 3. Ключ 2 — кувшин с крестом в кладовой")
	var phys = _lvl.get_node("PhysProps")
	var jar = null
	for p in phys.bodies:
		if p.kind == "jar_marked":
			jar = p
	_check(jar != null, "кувшин с крестом стоит")
	if jar:
		var from: Vector3 = jar.global_position + Vector3(2.5, 1.2, 0.3)
		await _put(from + Vector3(0.6, -1.2, 0.0), jar.global_position)
		print("    тел с физикой: %d" % phys.bodies.size())
		var st = phys.spawn("stone_throw", from, 0.0, false)
		var to: Vector3 = jar.global_position + Vector3.UP * 0.35 - from
		st.launch(to.normalized() * 9.0 + Vector3.UP * 0.6, Vector3.ZERO)
		for k in 9:
			await _frames(10)
			if is_instance_valid(st):
				print("    камень %s v %.1f  кувшин %s" % [st.global_position, st.linear_velocity.length(), jar.global_position if is_instance_valid(jar) else "разбит"])
		_check(not is_instance_valid(jar), "камнем кувшин разбит")
	var k1: Node3D = _kc._key_nodes[1]
	_check(k1 != null, "ключ остался в черепках")
	if k1:
		await _put(k1.global_position + Vector3(1.2, 0.0, 0.0), k1.global_position)
		_kc.interact()
		await _frames(30)
	_check(_gs.keys == 2 and _gs.current_checkpoint == "key2", "ключей 2, чекпойнт key2 (%d, %s)" % [_gs.keys, _gs.current_checkpoint])
	print("── 3б. Смерть с ключами 1 и 2 в кармане")
	await _die()
	_check(_gs.keys == 0 and _kc._key_nodes[0] != null and _kc._key_nodes[1] == null, "ключ 1 у тела, ключ 2 не лежит (%d)" % _gs.keys)
	_check(_jar() != null, "кувшин с крестом снова цел на месте")
	await _take(0)
	await _break_jar()
	_check(_jar() == null and _kc._key_nodes[1] != null, "кувшин снова разбит, ключ 2 в черепках")
	await _take(1)
	_check(_gs.keys == 2, "оба ключа снова взяты (%d)" % _gs.keys)

	print("── 4. Лестница: взять, нести, поставить")
	var ln: Node3D = _kc._ladder_node
	_check(ln != null, "лестница лежит во дворе")
	if ln:
		var mid: Vector3 = ln.global_position + ln.global_basis * Vector3(0, 0, -1.9)
		await _put(mid + Vector3(-1.0, 0.0, 0.0), mid)
		t = _kc._target()
		_check(not t.is_empty() and t[0] == "ladder", "подсказка у лестницы: %s" % [t])
		_kc.interact()
		await _frames(5)
	_check(_kc.carrying() and _pl.carrying, "несёт лестницу")
	# Скорость: идёт в открытую сторону двора, бег не включается
	await _put(_cell(4, 116), _cell(4, 112))
	var p0: Vector3 = _pl.global_position
	await _hold("move_forward", 1.5, true)
	var v := Vector2(_pl.global_position.x - p0.x, _pl.global_position.z - p0.z).length() / 1.5
	_check(v > 0.8 and v < 1.5, "с лестницей — только шаг ×0,6 (%.2f м/с, с Shift)" % v)
	_pl.crouch(true)
	# Присед не включается кнопкой (crouch() — для катсцен; проверяем запрет на клавише)
	_pl.crouch(false)
	Input.action_press("crouch")
	await _frames(3)
	Input.action_release("crouch")
	_check(not _pl.is_crouched(), "с лестницей не присесть")
	var pp: Vector3 = _kc.place_point()
	await _put(pp + Vector3(0.0, 0.0, 0.6), pp + Vector3(0.0, 1.0, -1.0))
	t = _kc._target()
	_check(not t.is_empty() and t[2] == "ПКМ — поставить", "у обвала: «ПКМ — поставить» (%s)" % [t])
	_kc.interact()
	await _frames(10)
	var li: Dictionary = _kc.ladder_info()
	_check(_gs.ladder_state == "placed" and not li.is_empty() and not _pl.carrying, "лестница поставлена")
	_check(_gs.current_checkpoint == "ladder", "чекпойнт после лестницы (%s)" % _gs.current_checkpoint)

	print("── 5. Подъём на крышу")
	if not li.is_empty():
		var foot: Vector3 = li.foot
		var n: Vector3 = li.n
		await _put(foot + n * 1.7, foot + Vector3.UP * 2.0)
		# Наверху — балка сгоревшего дома (3 м): не дольше, чем нужно, чтобы залезть и шагнуть на неё
		await _hold("move_forward", 3.4)
		await _frames(20)
		var top: float = li.top
		_check(absf(_pl.global_position.y - top) < 0.25 and _pl.is_on_floor(), "на крыше (y %.2f, крыша %.2f)" % [_pl.global_position.y, top])
		# Шаг назад с края — спуск, без ввода — висит
		# К краю крыши у лестницы, лицом к крыше — шаг назад
		await _put(foot - n * 0.5 + Vector3.UP * (top - foot.y), foot - n * 3.0 + Vector3.UP * (top - foot.y + 1.0))
		await _hold("move_back", 0.8)
		print("    шаг назад: d %.2f y %.2f" % [(_pl.global_position - foot).dot(n), _pl.global_position.y])
		var y_hang: float = _pl.global_position.y
		await _frames(30)
		_check(absf(_pl.global_position.y - y_hang) < 0.05 and _pl.global_position.y < top - 0.1, "с края — на лестницу, висит (%.2f)" % _pl.global_position.y)
		await _hold("move_back", 4.0)
		print("    спуск: d %.2f y %.2f пол %s" % [(_pl.global_position - foot).dot(n), _pl.global_position.y, _pl.is_on_floor()])
		_check(_pl.global_position.y < foot.y + 0.3, "спустился (%.2f)" % _pl.global_position.y)
		# Полировка демо 12: сгоревший дом — снова наверх и по балкам (на север, на запад, на север) к мосткам
		await _put(foot + n * 1.7, foot + Vector3.UP * 2.0)
		await _hold("move_forward", 3.4)
		var o: Vector3 = _cell(0, 0) - Vector3(0.5, 0.0, 0.5)
		var on_beams := true
		var walk_seen := true
		for wp: Vector2 in [Vector2(20.5, 91.5), Vector2(16.5, 91.5), Vector2(16.5, 87.5), Vector2(16.5, 86.0)]:
			var tp := Vector3(o.x + wp.x, 0.0, o.z + wp.y)
			for k in 240:
				var dd := Vector3(tp.x - _pl.global_position.x, 0.0, tp.z - _pl.global_position.z)
				if dd.length() < 0.15:
					break
				var ang: Vector2 = _pl.look_at_angles(Vector3(tp.x, _pl.global_position.y + 1.4, tp.z))
				_pl.set_look(ang.x, -0.2)
				Input.action_press("move_forward")
				Input.action_press("run")
				await _frames(2)
				if wp.y > 87.0 and not _pl.walk_only:
					walk_seen = false
			Input.action_release("move_forward")
			Input.action_release("run")
			if _pl.global_position.y < top - 0.3:
				on_beams = false
			print("    балки %s: %s" % [wp, _pl.global_position])
		_check(on_beams, "по балкам сгоревшего дома дошёл до мостков (y %.2f, верх %.2f)" % [_pl.global_position.y, top])
		_check(walk_seen, "на балках — только шагом")

	print("── 6. Ключ 3 — на крыше")
	var k2: Node3D = _kc._key_nodes[2]
	_check(k2 != null, "ключ на крыше лежит")
	if k2:
		await _put(k2.global_position + Vector3(0.0, 0.0, 1.2), k2.global_position)
		_check(_pl.global_position.y > _cell(15, 84).y + 3.0, "герой на крыше у ключа")
		_kc.interact()
		await _frames(30)
	_check(_gs.keys == 3 and _gs.current_checkpoint == "key3", "ключей 3, чекпойнт key3 (%d, %s)" % [_gs.keys, _gs.current_checkpoint])
	# Спуск: внизу наружной лестницы — чекпойнт
	var ds: Dictionary = kc.descent
	await _put(_cell(ds.cell.x, ds.cell.y), _cell(ds.cell.x, ds.cell.y - 3))
	await _frames(10)
	_check(_gs.current_checkpoint == "descent", "чекпойнт после спуска (%s)" % _gs.current_checkpoint)

	print("── 7. Засов")
	var dc: Vector3 = _kc._door_center
	await _put(dc + Vector3.RIGHT * 1.6 + Vector3(0, 0, 0.3), dc + Vector3.UP * 1.1)
	_kc.interact()
	await _frames(20)
	_check(not _gs.bolt_open, "изнутри засов не открыть")
	await _put(dc + Vector3.LEFT * 1.4, dc + Vector3.UP * 1.1)
	_kc.interact()
	await _frames(120)
	_check(_gs.bolt_open, "снаружи засов открыт")
	await _put(dc + Vector3.LEFT * 1.4, dc + Vector3.RIGHT * 3.0 + Vector3.UP * 1.0)
	await _hold("move_forward", 2.5)
	_check(_pl.global_position.x > dc.x + 0.8, "через дверь в дом (x %.2f, дверь %.2f)" % [_pl.global_position.x, dc.x])

	print("── 8. Три замка (сначала один — и смерть)")
	await _put(_cell(gate.from + 1, gate.row + 1), gc)
	_kc.interact()
	await _frames(20)
	_check(_gs.locks_open == 1, "снят один замок")
	await _die()
	_check(_gs.locks_open == 1 and _gs.keys == 1, "замок остался снят, ключей 1 из 3 (%d)" % _gs.keys)
	_check(_kc._key_nodes[2] != null and _jar() != null and _kc._key_nodes[0] == null,
		"ключ 3 снова на крыше, кувшин с крестом снова цел, ключ 1 (в замке) не вернулся")
	_kc._take_key(2)
	var jar2 = _jar()
	var jp: Vector3 = jar2.global_position
	_lvl.get_node("PhysProps").forget(jar2)
	jar2.queue_free()
	_kc._on_prop_broken("jar_marked", jp)
	await _frames(2)
	_kc._take_key(1)
	_check(_gs.keys == 3, "ключи 2 и 3 снова взяты (%d)" % _gs.keys)
	await _put(_cell(gate.from + 1, gate.row + 1), gc)
	for i in 2:
		_kc.interact()
		await _frames(20)
		if i < 1:
			t = _kc._target()
			_check(not t.is_empty() and t[2] == "Осталось замков: %d" % (1 - i), "подсказка: %s" % [t])
	await _frames(150)
	_check(_gs.gate_open and _gs.locks_open == 3, "решётка открыта")
	await _put(_cell(gate.from + 1, gate.row + 1), _cell(gate.from + 1, gate.row - 5))
	await _hold("move_forward", 3.0)
	_check(_pl.global_position.z < gz - 1.0, "прошёл решётку (z %.2f)" % _pl.global_position.z)

	print("── 9. Смерть: сделанное остаётся")
	await _die()
	_check(_gs.keys == 3 and _gs.gate_open and _gs.bolt_open and _gs.ladder_state == "placed", "после смерти ключи, решётка, засов, лестница на месте")
	_check(_kc.ladder_info().size() > 0 and _pl.ladders.size() == 1, "лестница по-прежнему подъём")

	print("── 10. Конец демо у ворот Антонии")
	var gp: Vector3 = _lvl.get("_gate_point")
	await _put(gp + Vector3(0.0, 0.0, 4.5), gp + Vector3.UP * 2.0)
	await _hold("move_forward", 2.0)
	await _frames(60)
	_check(_pl.locked, "конец демо начался (управление отнято)")

	print("ЦЕПОЧКА: ошибок %d" % _bad)
	quit()
