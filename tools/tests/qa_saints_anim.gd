extends SceneTree
## Движение святых, по 6 кадров подряд на лист (слева направо, сверху вниз):
## PART=walk|turn|heard|chase|grab|stairs|search|start|pair|first|kneel TAG=after
## xvfb-run -a <godot> --fixed-fps 60 --path . -s tools/tests/qa_saints_anim.gd → docs/qa/saints_anim/<часть>_<TAG>.png
## Без PART — все. OUT — другая папка, STEP — кадров игры между снимками, MODEL — saint_a / saint_b.
## Состояния Saint.State: сам класс здесь не назвать — автозагрузки появляются позже скрипта.
enum { PRAY, WANDER, ALERT, INVESTIGATE, SEARCH, CHASE, CATCH, SCENE }

var _out := _env("OUT", "docs/qa/saints_anim")
var _tag := _env("TAG", "after")
var _model := _env("MODEL", "saint_a")
var stage
var cam: Camera3D
var _shots: Array[Image] = []


static func _env(k: String, def: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else def


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	root.get_node("GameState").god_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(480, 480)
	for n in ["walk", "turn", "heard", "chase", "grab", "stairs", "search", "start", "pair", "first", "kneel"]:
		if _env("PART", n) != n:
			continue
		seed(7)
		stage = load("res://tools/tests/saint_stage.gd").new()
		root.add_child(stage)
		cam = Camera3D.new()
		cam.fov = 38.0
		stage.add_child(cam)
		cam.current = true
		await _frames(20)
		await call("_" + n)
		_sheet(n)
		stage.free()
	quit()


func _sheet(label: String) -> void:
	var w := _shots[0].get_width()
	var h := _shots[0].get_height()
	var sheet := Image.create(w * 3, h * 2, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_shots[i], Rect2i(0, 0, w, h), Vector2i(i % 3 * w, i / 3 * h))
	sheet.save_png("%s/%s_%s.png" % [_out, label, _tag])
	print("%s_%s" % [label, _tag])
	_shots.clear()


## Шесть снимков через step кадров; камера едет за целью (off — от неё, look — куда смотреть над полом).
func _six(step: int, s: Node3D, off: Vector3, look := 0.9) -> void:
	step = int(_env("STEP", str(step)))
	for i in 6:
		for k in step:
			var at := s.global_position
			cam.look_at_from_position(at + off, at + Vector3.UP * look)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		_shots.append(img)


func _walker(at: Vector3, to: Vector3) -> Node3D:
	var s = stage.saint(at, 0.0, _model)
	s.patrol.assign([to])
	s._enter(WANDER)
	s._timer = 0.0
	return s


func _walk() -> void:
	var s = _walker(Vector3(0, 0.02, 8), Vector3(0, 0, -20))
	await _frames(150)
	await _six(14, s, Vector3(3.3, 1.0, -0.6))


func _start() -> void:
	var s = _walker(Vector3(0, 0.02, 8), Vector3(0, 0, -20))
	s._timer = 1.0
	await _frames(58)
	await _six(8, s, Vector3(3.3, 1.0, -0.3))


## Стоит спиной к шуму — поворачивается на него (141°).
func _turn() -> void:
	var s = stage.saint(Vector3(0, 0.02, 4), 0.0, _model)
	await _frames(90)
	s.home_yaw = deg_to_rad(140)
	await _six(9, s, Vector3(1.6, 1.3, -2.9))


## Шёл — услышал шум сбоку: замер, слушает.
func _heard() -> void:
	var s = _walker(Vector3(0, 0.02, 8), Vector3(0, 0, -20))
	await _frames(150)
	s.hear(s.global_position + Vector3(7, 0, 2))
	await _six(17, s, Vector3(2.0, 1.2, -2.7))


func _chase() -> void:
	var s = stage.saint(Vector3(-6, 0.02, 20), 0.0, _model)
	await _frames(30)
	s._target = Vector3(-6, 0, -40)
	s._enter(CHASE)
	await _frames(70)
	s._lose = 9.0
	await _six(6, s, Vector3(3.7, 1.0, -0.7))


func _hero(at: Vector3) -> Node3D:
	var p: Node3D = load("res://scenes/actors/player.tscn").instantiate()
	stage.add_child(p)
	p.global_position = at
	p.locked = true
	return p


func _grab() -> void:
	var p := _hero(Vector3(-6, 0.02, 2.0))
	var s = stage.saint(Vector3(-6, 0.02, 6.0), 0.0, _model)
	s._player = p
	await _frames(30)
	cam.current = true
	s._target = p.global_position
	s._enter(CHASE)
	while s.global_position.distance_to(p.global_position) > 0.85:
		await process_frame
	s._enter(CATCH)
	await _frames(1)
	await _six(5, s, Vector3(2.9, 1.2, -0.5))


func _stairs() -> void:
	var s = _walker(Vector3(0, 0.02, 0.0), Vector3(0, 2, -20))
	await _frames(420)
	await _six(14, s, Vector3(2.6, 1.5, 1.3), 0.6)


func _search() -> void:
	var s = stage.saint(Vector3(0, 0.02, 4), 0.0, _model)
	await _frames(20)
	s._target = s.global_position
	s._enter(SEARCH)
	s._timer = 30.0
	s._search_left = 30.0
	await _frames(60)
	await _six(22, s, Vector3(1.7, 1.2, -2.7))


## Двое рядом: не в ногу.
func _pair() -> void:
	var a = _walker(Vector3(-0.6, 0.02, 8), Vector3(-0.6, 0, -20))
	var b = stage.saint(Vector3(0.7, 0.02, 8), 0.0, "saint_b")
	b.patrol.assign([Vector3(0.7, 0, -20)])
	b._enter(WANDER)
	b._timer = 0.0
	await _frames(150)
	await _six(16, a, Vector3(1.6, 1.2, -5.2))


## Первый святой: бьёт, замирает, встаёт.
func _first() -> void:
	var s = stage.saint(Vector3(0, 0.02, 4), 0.0, _model)
	s.strike_target = s.global_position + Vector3(0, 0.16, -0.55)
	s.start_strikes()
	s.strike_steady(true)
	await _frames(100)
	s.stop_strikes()
	await _frames(70)
	s.stand_and_leave()
	s.patrol.assign([Vector3(0, 0, -20)])
	await _six(30, s, Vector3(2.8, 1.1, -1.2), 0.75)


## Молится на коленях.
func _kneel() -> void:
	var s = stage.saint(Vector3(0, 0.02, 4), 0.0, _model)
	s.pray_anim = "pray_kneel"
	await _frames(100)
	await _six(20, s, Vector3(2.4, 0.9, -1.4), 0.55)
