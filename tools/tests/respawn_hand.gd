extends SceneTree
## Запуск: <godot> --headless --path . -s tools/tests/respawn_hand.gd
## Респавн: снимок руки восстанавливается точно (полировка демо 6, п. 8).
var _lvl: Node
var _aw
var _pl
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
	var h = _pl.hands()
	var ok := true
	# 1. Чекпойнт с пустой рукой → взял кувшин → поймали → рука пустая
	h.set_held("jug_small", 1)
	await _caught()
	print("1 пусто→кувшин→поймали: ", h.held_kind, " ", h.held_count, "  ", "OK" if h.held_count == 0 else "FAIL")
	ok = ok and h.held_count == 0
	# 2. Чекпойнт с кувшином → бросил → поймали → кувшин в руке
	h.set_held("jug_small", 1)
	_lvl._set_checkpoint("market", _lvl.cell_point(20, 150), 0.0)
	h.set_held("", 0)
	await _caught()
	print("2 кувшин→бросил→поймали: ", h.held_kind, " ", h.held_count, "  ", "OK" if h.held_kind == "jug_small" and h.held_count == 1 else "FAIL")
	ok = ok and h.held_count == 1
	# 3. Чекпойнт пройден, пока управление занято (отложен), с пустой рукой; потом взял 2 черепка → поймали → пусто
	h.set_held("", 0)
	_pl.set_locked(true)
	_lvl._set_checkpoint("n2", _lvl.cell_point(20, 108), 0.0)
	_pl.set_locked(false)
	h.set_held("shard_piece", 2)
	await _frames(5)
	await _caught()
	print("3 отложенный чекпойнт с пустой рукой→черепки→поймали: ", h.held_kind, " ", h.held_count, "  ", "OK" if h.held_count == 0 else "FAIL")
	ok = ok and h.held_count == 0
	# 4. Три черепка на чекпойнте → кинул один → поймали → три
	h.set_held("shard_piece", 3)
	_lvl._set_checkpoint("j3", _lvl.cell_point(12, 48), 0.0)
	h.set_held("shard_piece", 2)
	await _caught()
	print("4 три черепка→2→поймали: ", h.held_kind, " ", h.held_count, "  ", "OK" if h.held_count == 3 else "FAIL")
	ok = ok and h.held_count == 3
	print("ИТОГ: ", "OK" if ok else "FAIL")
	quit()
