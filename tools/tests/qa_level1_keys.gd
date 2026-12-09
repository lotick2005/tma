extends SceneTree
## Уровень 1, три ключа заставы и скала Антонии — проверочные кадры во тьме (свет светильника у камеры).
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_level1_keys.gd -- <папка> [набор]
## Наборы: keys (кладовая, двор с лестницей, обвал, лестница поставлена, крыши, застава закрыта / открыта),
## rock (скала с площади, щель с завалом, тропа), end (конец демо — кадры из глаз героя), all — всё.

const QaDark := preload("res://tools/tests/qa_dark.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder
var _out := ""


func _initialize() -> void:
	_run()


## Точка клетки (дробные колонка / ряд), на земле этой клетки; ряд меньше 0 — к стене Антонии.
func _c(c: float, r: float) -> Vector3:
	var rr := clampi(floori(r), 0, _q.h - 1)
	return Vector3(_q.x0 + c, _q.ground[rr], _q.z0 + r)


## Пол под точкой на крыше (ищет сверху).
func _roof(c: float, r: float) -> Vector3:
	var p := _c(c, r)
	var g: float = _qa.world.floor_at(p, 14.0, 4.0)
	p.y = p.y if is_nan(g) else g
	return p


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "docs/qa/level1_keys"
	var set_name: String = args[1] if args.size() > 1 else "all"
	root.get_node("/root/GameState").intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")
	if set_name == "end":
		await _end()
		quit()
		return
	_qa = QaDark.new(self, _lvl, _out)
	await _qa.setup()
	for i in 60:
		await physics_frame
	for s: String in (["keys", "rock"] if set_name == "all" else [set_name]):
		await call("_" + s)
	if set_name == "all":
		await _end_fresh()
	quit()


func _keys() -> void:
	var up := Vector3.UP * 1.6
	var kc: Node = _lvl.get("_keys")
	await _qa.shot_from(_c(12.5, 106.5) + up, _c(9.5, 106.5) + Vector3.UP * 0.5, "Кладовая торговца горшками: кувшины, с крестом — ключ", true)
	await _qa.shot_from(_c(6.5, 117.5) + up, _c(11.5, 114.5) + Vector3.UP * 0.4, "Двор торговца: лестница у стены", true)
	await _qa.shot_from(_c(20.5, 99.5) + up, _c(20.5, 94.0) + Vector3.UP * 2.2, "Обвал и стена дома: сюда ставят лестницу (до)", true)
	await _qa.shot_from(_c(8.5, 98.5) + up, _c(8.5, 92.0) + Vector3.UP * 1.2, "Обвал поперёк переулка: в рост, с балками", true)
	# Лестница поставлена
	var old: Node3D = kc.get("_ladder_node")
	if old:
		old.queue_free()
	root.get_node("/root/GameState").ladder_state = "placed"
	kc.call("_place_leaning")
	await _qa.shot_from(_c(21.5, 98.5) + up, _c(20.5, 94.5) + Vector3.UP * 2.0, "Лестница поставлена у обвала", true)
	await _qa.shot_from(_roof(20.5, 93.0) + up, _roof(15.5, 86.0) + Vector3.UP * 0.8, "Крыши: от лестницы на север (дыра, мостки)", true)
	await _qa.shot_from(_roof(16.0, 87.6) + up, _roof(14.6, 84.0) + Vector3.UP * 0.3, "Крыши: стражник с ключом, рука свисает", true)
	await _qa.shot_from(_roof(15.5, 83.0) + up, _roof(17.5, 76.0) + Vector3.UP * 0.5, "Крыши: к наружной лестнице вниз", true)
	await _qa.shot_from(_c(14.5, 91.5) + up, _c(14.5, 88.5) + Vector3.UP * 1.1, "Дверь на засове (с юга, изнутри — не открыть)", true)
	await _qa.shot_from(_c(22.5, 16.5) + up, _c(22.5, 12.0) + Vector3.UP * 1.2, "Застава: решётка закрыта, три замка", true)
	root.get_node("/root/GameState").gate_open = true
	kc.call("_open_gate", true)
	await _qa.shot_from(_c(22.5, 16.5) + up, _c(22.5, 9.0) + Vector3.UP * 1.2, "Застава: решётка открыта", true)


func _rock() -> void:
	var up := Vector3.UP * 1.6
	await _qa.shot_from(_c(11.0, 10.0) + up, _c(30.5, -6.0) + Vector3.UP * 17.0, "Скала Антонии с площади (тьма, светильник): отсвет по краю", true)
	await _qa.shot_from(_c(20.0, 6.0) + up, _c(30.5, -1.0) + Vector3.UP * 2.5, "Подножие скалы: тёплые пятна от жаровен площади", true)
	await _qa.shot_from(_c(24.0, 7.0) + up, _c(30.0, -3.0) + Vector3.UP * 3.5, "Скала и обломанный конец стены у ворот", true)
	await _qa.shot_from(_c(27.6, 1.8) + up, _c(29.1, -3.0) + Vector3.UP * 1.0, "Щель между стеной и скалой: завал", true)
	await _qa.shot_from(_c(28.8, 1.2) + up, _c(29.4, -6.0) + Vector3.UP * 1.4, "Щель вплотную: отсвет за завалом", true)
	await _qa.shot_from(_c(31.0, 4.0) + up, _c(31.0, -4.0) + Vector3.UP * 14.0, "Скала вплотную: голый камень, облицовка наверху", true)


## Конец демо в том же прогоне не запустить (камера QA): отдельный уровень.
func _end_fresh() -> void:
	_lvl.queue_free()
	await process_frame
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")
	await _end()


func _end() -> void:
	paused = false
	root.content_scale_size = Vector2i(640, 480)
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	if _lvl.has_method("is_day") and _lvl.call("is_day"):
		_lvl.call("toggle_day")
	var gs := root.get_node("/root/GameState")
	gs.has_lamp = true
	var player: Node3D = _lvl.get_node("Player")
	if player.has_method("set_lamp"):
		player.call("set_lamp", true, true)
	for s in _lvl.get("_saints"):
		(s as Node3D).visible = false
	var gate: Vector3 = _lvl.get("_gate_point")
	player.call("teleport", gate + Vector3(0.0, 0.1, 1.6), 0.0, 0.0)
	for i in 30:
		await physics_frame
	_lvl.call("_on_exit_body_entered", player)
	var n := 100
	var times := [9.0, 12.5, 15.8, 17.2]
	for t: float in times:
		await create_timer(t - (0.0 if n == 100 else float(times[n - 101]))).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(_out)
		var path := "%s/%03d" % [_out, n]
		root.get_viewport().get_texture().get_image().save_png(path + ".png")
		var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
		f.store_string("Конец демо: %.1f с после ворот" % t)
		f.close()
		n += 1
