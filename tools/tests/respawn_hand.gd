extends SceneTree
## Запуск: <godot> --headless --path . -s tools/tests/respawn_hand.gd
## Респавн (полировка демо 11, п. 9): после смерти рука всегда пустая, а взятый предмет лежит там, где его взяли, —
## в том числе если чекпойнт пройден с предметом в руке (раньше снимок руки возвращал кувшин в руку, а прежний тест
## это и проверял как «правильное» поведение — поэтому баг не ловился).
var _lvl: Node
var _aw
var _pl
var _phys
func _initialize() -> void:
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _caught() -> void:
	_aw.caught_by_saint(_lvl.saints()[0], _pl)
	await _frames(40)
	while _aw.busy or _pl.locked:
		await process_frame
	await _frames(3)


## Ближайший к точке предмет с физикой этого вида (настоящий, из уровня).
func _find(kind: String, near := Vector3.ZERO) :
	var best = null
	for p in _phys.bodies:
		if is_instance_valid(p) and p.kind == kind and (best == null or p.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = p
	return best


## Лежит ли предмет этого вида в мире в пределах 5 см от точки.
func _lies_at(kind: String, at: Vector3) -> bool:
	for p in _phys.bodies:
		if is_instance_valid(p) and p.kind == kind and p.global_position.distance_to(at) < 0.05:
			return true
	return false


func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	await _frames(10)
	paused = false
	await _frames(60)
	_aw = root.get_node("/root/Awaken")
	_pl = _lvl.get_node("Player")
	_phys = _lvl.get_node("PhysProps")
	var h = _pl.hands()
	var ok := true
	var kinds := {}
	for p in _phys.bodies:
		kinds[p.kind] = int(kinds.get(p.kind, 0)) + 1
	print("предметы с физикой: ", kinds)
	var pick_kind := "jug_small" if kinds.has("jug_small") else String(kinds.keys()[0])
	# 1. Чекпойнт с пустой рукой → взял предмет → поймали → рука пустая, предмет на месте
	var p = _find(pick_kind)
	var at: Vector3 = p.global_position
	h.take(p)
	await _frames(3)
	await _caught()
	var r1: bool = h.held_count == 0 and _lies_at(pick_kind, at)
	print("1 пусто→взял→поймали: в руке ", h.held_count, ", на месте ", _lies_at(pick_kind, at), "  ", "OK" if r1 else "FAIL")
	ok = ok and r1
	# 2. Взял → прошёл чекпойнт с предметом в руке → поймали → рука пустая, предмет там, где взят (баг из отзыва)
	p = _find(pick_kind, at)
	at = p.global_position
	h.take(p)
	await _frames(3)
	_lvl._set_checkpoint("market", _lvl.cell_point(20, 150), 0.0)
	await _caught()
	var r2: bool = h.held_count == 0 and _lies_at(pick_kind, at)
	print("2 взял→чекпойнт с предметом→поймали: в руке ", h.held_count, ", на месте ", _lies_at(pick_kind, at), "  ", "OK" if r2 else "FAIL")
	ok = ok and r2
	# 3. Отложенный чекпойнт (управление занято) с предметом в руке → поймали → пусто, предмет на месте
	p = _find(pick_kind, at)
	at = p.global_position
	h.take(p)
	await _frames(3)
	_pl.set_locked(true)
	_lvl._set_checkpoint("n2", _lvl.cell_point(20, 108), 0.0)
	_pl.set_locked(false)
	await _frames(5)
	await _caught()
	var r3: bool = h.held_count == 0 and _lies_at(pick_kind, at)
	print("3 отложенный чекпойнт с предметом→поймали: в руке ", h.held_count, ", на месте ", _lies_at(pick_kind, at), "  ", "OK" if r3 else "FAIL")
	ok = ok and r3
	# 4. Предметов в мире после трёх смертей столько же, сколько в начале (ничего не пропало и не задвоилось)
	var n := 0
	for q in _phys.bodies:
		if is_instance_valid(q) and q.kind == pick_kind:
			n += 1
	var r4: bool = n == int(kinds[pick_kind])
	print("4 число «", pick_kind, "» в мире: ", n, " (было ", kinds[pick_kind], ")  ", "OK" if r4 else "FAIL")
	ok = ok and r4
	print("ИТОГ: ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)
