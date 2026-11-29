extends SceneTree
## Полировка демо 6: первый святой роняет камень у тела; святой у выхода из подвала — один раз (в 4–5 м, смотрит, уходит).
## Запуск: <godot> --headless --path . -s tools/tests/saints_demo6.gd
var _lvl: Node
func _initialize() -> void:
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await process_frame
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	await _frames(10)
	paused = false
	await _frames(60)
	var fs = _lvl.get("_first_saint")
	print("first saint state: ", fs.state_name(), " stone visible: ", fs.get("_stone").visible)
	# Катсцена: имитируем конец — уровень зовёт first_saint_leave
	_lvl.set("_first_scene", true)
	_lvl.first_saint_leave()
	await _frames(120)
	var st = _lvl.get_node_or_null("DroppedStone")
	print("stone in hand after leave: ", fs.get("_stone").visible, "  dropped on ground: ", st != null, " at ", st.global_position if st else Vector3.ZERO, " victim head ", _lvl._victim_head())
	await _frames(200)
	print("first saint state after leave: ", fs.state_name())
	# Святой у подвала: герой вошёл в дом — святой встал у выхода
	var pl = _lvl.get_node("Player")
	pl.teleport(_lvl.cell_point(13, 161) + Vector3.UP * 0.1, 0.0)
	await _frames(20)
	var door: Vector3 = _lvl.cell_point(11, 161)
	print("in cellar zone: watch=", _lvl.get("_cellar_watch"), " saint dist to door=", fs.global_position.distance_to(door), " state ", fs.state_name())
	pl.teleport(_lvl.cell_point(10, 158) + Vector3.UP * 0.1, 0.0)
	await _frames(30)
	print("exited: watch=", _lvl.get("_cellar_watch"), " state ", fs.state_name())
	await create_timer(4.2).timeout
	print("after look: state ", fs.state_name(), " patrol ", fs.patrol.size())
	# Второй вход — больше не появляется
	pl.teleport(_lvl.cell_point(13, 161) + Vector3.UP * 0.1, 0.0)
	await _frames(20)
	pl.teleport(_lvl.cell_point(10, 158) + Vector3.UP * 0.1, 0.0)
	await _frames(20)
	await create_timer(1.0).timeout
	print("second exit: watch=", _lvl.get("_cellar_watch"), " saint dist to door=", fs.global_position.distance_to(door))
	quit()
