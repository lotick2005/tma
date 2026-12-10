extends SceneTree
## Полировка демо 9 — проверочные кадры во тьме (tools/tests/qa_dark.gd) и днём.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_polish9.gd -- <папка> <набор> [--day]
## Наборы: cellar (дом с подвалом, путь к записке «Подвал», груда), cloth (плащи и ткань), shields (щиты у баррикады),
## bodies (тела новых моделей), stretcher (носилки), market (рынок с трёх точек), plaza (площадь после пробуждения),
## spots (места, которые чинили по п. 3), all — всё во тьме.
## С --day — днём, без вступления (рынок, площадь).

const QaDark := preload("res://tools/tests/qa_dark.gd")
const D := preload("res://data/level_1_western_street.gd")

var _lvl: Node3D
var _qa
var _q: QuarterBuilder


func _initialize() -> void:
	_run()


func _c(c: float, r: float, below := false) -> Vector3:
	var p := _q.cell_center(floori(c), floori(r)) + Vector3(fmod(c, 1.0) - 0.5 if fmod(c, 1.0) != 0.0 else 0.0, 0.0,
		fmod(r, 1.0) - 0.5 if fmod(r, 1.0) != 0.0 else 0.0)
	if below:
		p.y -= float(D.QUARTER.basement_depth)
	return p


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "docs/qa/polish9"
	var set_name: String = args[1] if args.size() > 1 else "all"
	var day := args.has("--day")
	root.get_node("/root/GameState").intro_done = not day
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	_lvl.set("use_menu", false)  # сразу вступление, без главного меню
	root.add_child(_lvl)
	if day and _lvl.has_node("Intro"):
		_lvl.get_node("Intro").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	_q = _lvl.get("_quarter")
	_qa = QaDark.new(self, _lvl, out)
	if day:
		# Днём: свет дня, без светильника у камеры
		await _qa.setup_day()
	else:
		await _qa.setup()
	# Физика улеглась (предметы с физикой — как увидит игрок)
	for i in 120:
		await physics_frame
	var sets := ["cellar", "cloth", "shields", "bodies", "stretcher", "market", "plaza", "spots"] if set_name == "all" else [set_name]
	for s: String in sets:
		await call("_" + s)
	quit()


func _cellar() -> void:
	await _qa.shot_from(_c(9.6, 161.5) + Vector3.UP * 1.6, _c(13.0, 161.5) + Vector3.UP * 0.6, "Дом с подвалом: от двери (11, 161) внутрь", true)
	await _qa.shot_from(_c(12.2, 160.6) + Vector3.UP * 1.6, _c(14.5, 162.8) + Vector3.UP * 0.2, "Дом с подвалом: комната, путь к лестнице", true)
	await _qa.shot_from(_c(12.5, 162.3) + Vector3.UP * 1.6, _c(16.0, 159.4) + Vector3.UP * 0.5, "Дом с подвалом: кладовая у северной стены", true)
	await _qa.shot_from(_c(16.6, 163.4) + Vector3.UP * 1.6, _c(13.5, 160.0) + Vector3.UP * 0.4, "Дом с подвалом: от оссуария к двери", true)
	await _qa.shot_from(_c(13.6, 163.3) + Vector3.UP * 1.65, _c(15.5, 163.4, true) + Vector3.UP * 0.4, "Лестница вниз в подвал", true)
	await _qa.shot_from(_c(15.8, 162.6, true) + Vector3.UP * 1.6, _c(14.2, 159.4, true) + Vector3.UP * 0.1, "Подвал: путь к записке «Подвал» (СЗ угол)", true)
	await _qa.shot_from(_c(14.3, 162.4, true) + Vector3.UP * 1.6, _c(16.8, 160.6, true) + Vector3.UP * 0.4, "Подвал: груда у восточной стены", true)
	await _qa.shot_from(_c(14.6, 159.6, true) + Vector3.UP * 1.6, _c(16.9, 161.8, true) + Vector3.UP * 0.4, "Подвал: груда от записки", true)


func _cloth() -> void:
	for e: Array in _lvl.get("_placer").placed:
		var k: String = e[0]
		if k in ["cloak", "cloak_cloth", "cover_cloth", "shroud_pile", "shroud_strip", "stall_cloth_red", "stall_cloth_ochre", "stall_cloth_white"]:
			var xf: Transform3D = e[1]
			await _qa.shot_at(xf.origin, 1.5, "Ткань: %s у %s" % [k, _lvl.get("_placer")._where(xf.origin)])


func _shields() -> void:
	var gate := _c(22.0, 0.0) + Vector3(-0.2, 0.0, -1.0)
	await _qa.shot_from(gate + Vector3(-1.5, 1.6, 10.5), gate + Vector3(-3.0, 0.4, 6.0), "Щиты у баррикады (с юга)", true)
	await _qa.shot_from(gate + Vector3(-6.5, 1.6, 7.5), gate + Vector3(-3.5, 0.4, 5.0), "Щиты у баррикады (с запада)", true)
	await _qa.shot_from(gate + Vector3(1.0, 1.6, 6.0), gate + Vector3(-4.0, 0.4, 4.5), "Баррикада с востока", true)


func _bodies() -> void:
	var seen := {}
	for b: Array in CorpsePlacer.placed_bodies:
		var label: String = b[0]
		var hips: Vector3 = b[1]
		if b[2]:
			continue
		await _qa.shot_at(hips, 1.9, "Тело: " + label)


func _stretcher() -> void:
	for e: Array in _lvl.get("_placer").placed:
		if e[0] == "stretcher":
			var xf: Transform3D = e[1]
			await _qa.shot_at(xf.origin, 2.2, "Носилки у %s" % _lvl.get("_placer")._where(xf.origin))


func _market() -> void:
	await _qa.shot_from(_c(13.5, 147.6) + Vector3.UP * 1.6, _c(13.5, 136.0) + Vector3.UP * 0.6, "Рынок: проход B с юга", true)
	await _qa.shot_from(_c(6.5, 146.0) + Vector3.UP * 1.6, _c(6.5, 133.0) + Vector3.UP * 0.6, "Рынок: проход A с юга", true)
	await _qa.shot_from(_c(20.0, 146.0) + Vector3.UP * 1.6, _c(13.0, 137.0) + Vector3.UP * 0.8, "Рынок с главной дороги", true)
	var placer: PropPlacer = _lvl.get("_placer")
	for e: Array in placer.placed:
		var xf: Transform3D = e[1]
		var r := xf.origin.z - _q.z0
		if e[0] in ["stall", "market_stall_fallen", "market_stall_fallen_fwd", "lamb_pen", "table"] and r > 126.0 and r < 151.0:
			# Спереди лотка (−Z лотка), со стороны прохода
			var front := xf.basis.orthonormalized() * Vector3(0.0, 0.0, -1.0)
			var eye := xf.origin + front * 2.3 + xf.basis.orthonormalized().x * 0.6 + Vector3.UP * 1.6
			await _qa.shot_from(eye, xf.origin + Vector3.UP * 0.4, "Рынок: %s у %s" % [e[0], placer._where(xf.origin)], true)


func _plaza() -> void:
	var placer: PropPlacer = _lvl.get("_placer")
	var c: Vector3 = _lvl.map_point(Vector2(-20.0, -20.0))
	await _qa.shot_from(_lvl.map_point(Vector2(-20.0, -34.0)) + Vector3.UP * 1.6, c + Vector3.UP * 0.5, "Площадь: от места пробуждения", true)
	for e: Array in placer.placed:
		var xf: Transform3D = e[1]
		if e[0] in ["market_stall_fallen", "market_stall_fallen_fwd", "dove_cage_crushed"] and xf.origin.z - _q.z0 > 187.0:
			await _qa.shot_at(xf.origin, 2.6, "Площадь после пробуждения: %s у %s" % [e[0], placer._where(xf.origin)])


func _spots() -> void:
	for s: Array in SPOTS:
		await _qa.shot_from(_c(s[0], s[1], s.size() > 5 and s[5]) + Vector3.UP * 1.6, _c(s[2], s[3], s.size() > 5 and s[5]) + Vector3.UP * 0.3, s[4], true)


## Места из п. 3 (предметы сквозь стены): [кол., ряд камеры, кол., ряд цели, подпись, в подвале].
const SPOTS := [
	[6.5, 157.5, 4.5, 155.8, "п. 3: черепки во дворе гончара (раньше проваливались под пол после толчка)"],
	[18.0, 102.0, 19.5, 100.1, "п. 3: черепок на площадке J2 у поста (раньше уходил в мостовую)"],
	[14.5, 98.0, 12.5, 96.1, "п. 3: кувшин у молящегося на J2 (раньше лежал «криво», на 2 точках)"],
	[19.5, 104.5, 17.5, 101.9, "п. 3: кувшин у поста на J2 (раньше — на 2 точках)"],
	[9.5, 167.5, 9.0, 165.6, "п. 3: кувшин у подвала на ступенях террасы (лежит на пандусе коллизии)"],
]


func _plaza_top() -> void:
	var c: Vector3 = _lvl.map_point(Vector2(-5.0, -10.0))
	_qa.cam.fov = 70.0
	await _qa.shot_from(c + Vector3(0.0, 26.0, 9.0), c, "Площадь сверху (север — вверх)", true)
	var m := _c(14.0, 139.0)
	await _qa.shot_from(m + Vector3(0.0, 15.0, 5.0), m, "Рынок сверху (север — вверх)", true)
