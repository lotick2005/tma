extends SceneTree
## Движение ангела, по 6 кадров подряд на лист (слева направо, сверху вниз):
## PART=flap|fold|eye|turn|grab|twitch xvfb-run -a <godot> --fixed-fps 30 --path . -s tools/tests/qa_angel_moves.gd
## → docs/qa/angel/move_<часть>.png. Без PART — все. OUT — другая папка. SIDE=1 — взмах сбоку.
var _out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "docs/qa/angel"
var lvl
var a
var p
var _shots: Array[Image] = []


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	_shots.append(img)


func _sheet(label: String) -> void:
	var w := _shots[0].get_width()
	var h := _shots[0].get_height()
	var sheet := Image.create(w * 3, h * 2, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_shots[i], Rect2i(0, 0, w, h), Vector2i(i % 3 * w, i / 3 * h))
	sheet.resize(w * 6, h * 4, Image.INTERPOLATE_NEAREST)
	sheet.save_png("%s/move_%s.png" % [_out, label])
	print("move_%s: %d кадров" % [label, _shots.size()])
	_shots.clear()


func _stage(hero: Vector3, at: Vector3, yaw := 0.0) -> void:
	a.reset()
	a.hold(true)
	a.global_position = at
	a._yaw = yaw
	a._rig.reset()
	p.teleport(hero, 0.0)
	p.set_look(0.0, deg_to_rad(5.0))
	# Пока ждёт — героя не знает, стоит как поставили
	a.player = null
	await _frames(40)
	a._yaw = yaw
	a.player = p


## Кадры через step кадров игры.
func _six(step: int) -> void:
	for i in 6:
		await _shot()
		await _frames(step - 1)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	seed(4)
	lvl = load("res://scenes/levels/test_angel.tscn").instantiate()
	root.add_child(lvl)
	await _frames(10)
	paused = false
	a = lvl.angel
	p = lvl.get_node("Player")
	lvl.set_physics_process(false)
	a.kill_angle = 0.0
	a.twitch_min = 90.0
	a.twitch_max = 90.0
	a._rig._twitch_t = 90.0
	for id in ["crouch", "lamp", "cover"]:
		root.get_node("GameState").hints_shown[id] = true
	var part := OS.get_environment("PART")
	for n in ["flap", "twitch", "fold", "eye", "turn", "grab"]:
		if part == "" or part == n:
			await call("_" + n)
	quit()


func _camera(at: Vector3, to: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.cull_mask = p.eye_camera().cull_mask
	lvl.add_child(cam)
	cam.look_at_from_position(at, to)
	cam.current = true
	return cam


## Дрейф: полный взмах — 3,3 с.
func _flap() -> void:
	await _stage(Vector3(0, 0.05, 1.2), Vector3(0, 0, -3.2))
	if OS.get_environment("SIDE") != "":
		_camera(Vector3(3.6, 1.8, -1.6), Vector3(0, 1.7, -3.4))
	await _six(16)
	_sheet("flap")


## Рывок одного крыла.
func _twitch() -> void:
	await _stage(Vector3(0, 0.05, 1.2), Vector3(0, 0, -3.2))
	a._rig.twitch(0)
	await _six(4)
	_sheet("twitch")


## Заметил: замер, диск рывком, крылья сложились, сорвался.
func _fold() -> void:
	await _stage(Vector3(0, 0.05, 1.2), Vector3(0, 0, -6.4), 1.1)
	_camera(Vector3(1.9, 1.6, -2.3), Vector3(0.0, 1.6, -5.6))
	a._set_mode(0)
	a._eye_t = 100.0
	a.start_chase()
	for wait in [1, 9, 11, 6, 6, 9]:
		await _frames(wait)
		await _shot()
	_sheet("fold")


func _eye() -> void:
	await _stage(Vector3(0, 0.05, -20.0), Vector3(0, 0, -23.6))
	a.drift_speed = 0.0
	a.chase_speed = 0.0
	a.chase_area.clear()
	a._set_mode(0)
	a._unseen = 0.0
	a.set_eye(1)
	for wait in [11, 9, 11, 9, 20, 0]:
		await _frames(wait)
		await _shot()
	_sheet("eye")


## Угол коридора: смотрим из второго отрезка, как он влетает в поворот.
func _turn() -> void:
	await _stage(Vector3(11.0, 0.05, -36.5), Vector3(0, 0, -27.0), PI)
	_camera(Vector3(4.4, 2.1, -35.5), Vector3(0.0, 1.5, -36.6))
	a._set_mode(0)
	a.start_chase()
	a.target = p.global_position
	a._eye_t = 100.0
	var guard := 0
	while a.global_position.z > -34.7 and guard < 300:
		await process_frame
		a.target = p.global_position
		guard += 1
	await _six(5)
	_sheet("turn")


func _grab() -> void:
	await _stage(Vector3(0, 0.05, -20.0), Vector3(0, 0, -26.0))
	a._set_mode(0)
	a.start_chase()
	a._eye_t = 100.0
	var guard := 0
	while not a.lunging and guard < 200:
		await process_frame
		guard += 1
	await _frames(2)
	for wait in [3, 3, 4, 4, 5, 8]:
		await _shot()
		await _frames(wait)
	_sheet("grab")
