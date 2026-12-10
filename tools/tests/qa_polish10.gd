extends SceneTree
## Полировка демо 10 — проверочные кадры: рынок под мостом Уилсона (плотнее), площадь после пробуждения, печь гончара.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_polish10.gd -- <папка> <набор> [--day]
## Наборы: market (рынок с трёх точек и по рядам), top (рынок сверху из-под моста — для себя), plaza (площадь после
## пробуждения), kiln (мастерская гончара), all — всё. С --day — днём, без вступления (рынок; площадь — с дневными
## лотками вступления, как в первом кадре катсцены).
## Первый кадр катсцены вступления — tools/tests/qa_intro9.gd (-- <папка> 0.6).

const QaDark := preload("res://tools/tests/qa_dark.gd")
const D := preload("res://data/level_1_western_street.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder
var _day := false


func _initialize() -> void:
	_run()


func _c(c: float, r: float) -> Vector3:
	return _q.cell_center(floori(c), floori(r)) + Vector3(c - floorf(c) - 0.5, 0.0, r - floorf(r) - 0.5)


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "docs/qa/polish10"
	var set_name: String = args[1] if args.size() > 1 else "all"
	_day = args.has("--day")
	root.get_node("/root/GameState").intro_done = not _day
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	_lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(_lvl)
	if _day and _lvl.has_node("Intro"):
		_lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")
	_qa = QaDark.new(self, _lvl, out)
	if _day:
		await _qa.setup_day()
	else:
		await _qa.setup()
	for i in 120:
		await physics_frame
	var sets := ["market", "plaza", "kiln"] if set_name == "all" else [set_name]
	for s: String in sets:
		await call("_" + s)
	quit()


func _tag() -> String:
	return "днём" if _day else "во тьме"


func _market() -> void:
	var t := _tag()
	# Три точки: с главной дороги с юга, из ряда A с юга, из ряда B с севера
	await _qa.shot_from(_c(20.5, 147.6) + Vector3.UP * 1.6, _c(11.0, 137.0) + Vector3.UP * 0.5, "Рынок %s: с главной дороги с юга" % t, true)
	await _qa.shot_from(_c(6.95, 146.8) + Vector3.UP * 1.6, _c(6.95, 133.0) + Vector3.UP * 0.4, "Рынок %s: ряд A с юга" % t, true)
	await _qa.shot_from(_c(13.4, 130.6) + Vector3.UP * 1.6, _c(13.4, 143.5) + Vector3.UP * 0.4, "Рынок %s: ряд B с севера" % t, true)
	# Ряды по товару
	await _qa.shot_from(_c(19.6, 130.8) + Vector3.UP * 1.6, _c(9.0, 128.0) + Vector3.UP * 0.4, "Рынок %s: северный ряд (хлеб, загон, ткани, зерно)" % t, true)
	await _qa.shot_from(_c(20.3, 129.5) + Vector3.UP * 1.6, _c(23.8, 139.0) + Vector3.UP * 0.4, "Рынок %s: винно-масляный ряд за дорогой" % t, true)
	await _qa.shot_from(_c(18.6, 145.3) + Vector3.UP * 1.6, _c(6.0, 147.5) + Vector3.UP * 0.3, "Рынок %s: южный ряд (хлеб, зерно, меняла)" % t, true)
	await _qa.shot_from(_c(21.0, 144.6) + Vector3.UP * 1.6, _c(26.0, 146.5) + Vector3.UP * 0.3, "Рынок %s: юго-восток (ткани, вино)" % t, true)
	if not _day:
		# Брошенное вблизи: повалённая стойка амфор, мешки, ковры, хлеб
		var placer: PropPlacer = _lvl.get("_placer")
		for e: Array in placer.placed:
			var xf: Transform3D = e[1]
			var r := xf.origin.z - _q.z0
			if e[0] in ["amphora_rack_fallen", "rug_unrolled_blue", "bread_ground", "sack_fallen"] and r > 126.0 and r < 149.0:
				await _qa.shot_at(xf.origin, 2.4, "Рынок во тьме вблизи: %s у %s" % [e[0], placer._where(xf.origin)])


func _top() -> void:
	_qa.cam.fov = 100.0
	for p: Vector2 in [Vector2(6.5, 131.0), Vector2(6.5, 140.0), Vector2(13.5, 131.0), Vector2(13.5, 140.0), Vector2(23.0, 131.0),
			Vector2(23.0, 140.0), Vector2(8.0, 146.0), Vector2(16.0, 146.0), Vector2(25.0, 146.0)]:
		var c := _c(p.x, p.y)
		_qa.cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		await _qa.shot_from(c + Vector3(0.0, 4.6, 0.0), c, "сверху (%.0f, %.0f), север — вверх" % [p.x, p.y], true)
	_qa.cam.fov = 75.0


func _plaza() -> void:
	var c: Vector3 = _lvl.map_point(Vector2(-20.0, -20.0))
	var t := _tag()
	await _qa.shot_from(_lvl.map_point(Vector2(-20.0, -34.0)) + Vector3.UP * 1.6, c + Vector3.UP * 0.5, "Площадь %s: от места пробуждения" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-12.0, -22.0)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-30.0, -14.0)) + Vector3.UP * 0.3, "Площадь %s: западный край" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-16.0, -26.0)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-10.0, -36.0)) + Vector3.UP * 0.3, "Площадь %s: южный край" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-18.0, -10.0)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-30.0, 2.0)) + Vector3.UP * 0.3, "Площадь %s: северо-запад" % t, true)
	# Ряды у краёв (INTRO.day_market): у западной стены, у Западной стены Храма, на юго-западе
	await _qa.shot_from(_lvl.map_point(Vector2(-34.0, 6.5)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-41.0, 13.0)) + Vector3.UP * 0.4, "Площадь %s: ряды у западной стены (вино, ящики, клетки)" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-8.0, -1.0)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-2.0, 5.0)) + Vector3.UP * 0.4, "Площадь %s: ряды у стены Храма (хлеб, ткани, вино)" % t, true)
	await _qa.shot_from(_lvl.map_point(Vector2(-31.0, -18.5)) + Vector3.UP * 1.6, _lvl.map_point(Vector2(-39.0, -23.0)) + Vector3.UP * 0.4, "Площадь %s: юго-запад (зерно)" % t, true)
	if not _day:
		var placer: PropPlacer = _lvl.get("_placer")
		for e: Array in placer.placed:
			var xf: Transform3D = e[1]
			if e[0] in ["amphora_rack_fallen", "rug_unrolled_red", "bread_ground"] and xf.origin.z - _q.z0 > 187.0:
				await _qa.shot_at(xf.origin, 2.4, "Площадь во тьме вблизи: %s у %.0f, %.0f" % [e[0], xf.origin.x, xf.origin.z])


func _kiln() -> void:
	var k := _c(3.5, 153.5)
	var placer: PropPlacer = _lvl.get("_placer")
	for e: Array in placer.placed:
		if e[0] == "kiln":
			k = (e[1] as Transform3D).origin
	var t := _tag()
	await _qa.shot_from(_c(6.5, 157.3) + Vector3.UP * 1.6, k + Vector3.UP * 0.6, "Мастерская гончара %s: печь со двора" % t, true)
	await _qa.shot_from(_c(4.0, 156.6) + Vector3.UP * 1.5, k + Vector3.UP * 0.35, "Мастерская гончара %s: топка вблизи" % t, true)
	await _qa.shot_from(_c(9.5, 154.5) + Vector3.UP * 1.6, k + Vector3.UP * 1.0, "Мастерская гончара %s: от входа (дым над печью)" % t, true)
