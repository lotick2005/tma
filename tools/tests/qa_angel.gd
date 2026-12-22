extends SceneTree
## Кадры ангела (этап 6, часть 1): xvfb-run -a <godot> --path . -s tools/tests/qa_angel.gd → docs/qa/angel/
## Глазами героя в тестовом коридоре: три фазы глаза, погоня, вид сзади, зал, ладонь, ослепление, касание.
## Заодно печатает нагрузку кадра: треугольники и вызовы отрисовки.
const OUT := "docs/qa/angel"
## PART=still — неподвижные кадры, PART=move — погоня и касание; пусто — всё.
var _part := OS.get_environment("PART")
var lvl
var a
var p
var _worst := [0, 0]


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/%s.png" % [OUT, label])
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_worst = [maxi(_worst[0], tris), maxi(_worst[1], calls)]
	print("%-16s треугольников %d, вызовов %d, глаз до героя %.1f м" % [label, tris, calls,
		p.eye_camera().global_position.distance_to(a.eye_point())])


## Герой и ангел на местах, ангел замер (HOLD: времена стоят), повёрнут yaw (0 — к герою).
func _stage(hero: Vector3, at: Vector3, eye: int, yaw := 0.0) -> void:
	a.hold(true)
	a.global_position = at
	a.blind = 0.0
	a._tail_mid = Vector3.INF
	a._yaw = yaw
	a._eye_node.visible = true
	p.teleport(hero, 0.0)
	a.set_eye(eye)
	a.openness = [0.0, 0.42, 1.0][eye]
	a.white = [0.0, 0.5, 1.0][eye]
	if eye == 1:
		a._eye_t = a.warning_time * 0.15
	await _frames(45)
	p.set_look(0.0, deg_to_rad(4.0))
	await _frames(3)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await process_frame
	lvl = load("res://scenes/levels/test_angel.tscn").instantiate()
	root.add_child(lvl)
	await _frames(20)
	paused = false
	a = lvl.angel
	p = lvl.get_node("Player")
	p.set_look(0.0, 0.0)
	lvl.set_physics_process(false)
	seed(4)
	for id in ["crouch", "lamp", "cover"]:
		root.get_node("GameState").hints_shown[id] = true

	if _part != "move":
		await _still()
	if _part != "still":
		await _move()
	print("худший кадр: треугольников %d, вызовов %d" % _worst)
	quit()


func _still() -> void:
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -24.2), 0)
	await _shot("1_closed")
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -24.2), 1)
	await _shot("2_warning")
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -24.2), 2)
	await _shot("3_open")
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -29.0), 0)
	await _shot("1_closed_far")
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -29.0), 2)
	await _shot("3_open_far")
	# Сзади: отвёрнут от героя
	a.player = null
	for e in [0, 2]:
		await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -23.6), e, PI)
		await _shot("back_open" if e == 2 else "back_closed")
	a.player = p
	# Зал: дрейф издалека
	await _stage(Vector3(0.4, 0.05, 1.2), Vector3(0.6, 0, -6.4), 0)
	await _shot("hall")
	# Ладонь: открытый глаз за спиной — тень героя на полу; и глаз перед лицом
	await _stage(Vector3(0, 0.05, -24), Vector3(0, 0, -20.5), 2, PI)
	p.set_look(0.0, deg_to_rad(-25.0))
	await _frames(3)
	await _shot("shadow")
	Input.action_press("kneel")
	await _frames(40)
	await _shot("palm")
	Input.action_release("kneel")
	await _frames(30)
	# Ослепление
	await _stage(Vector3(0, 0.05, -20), Vector3(0, 0, -24.2), 2)
	a.set_physics_process(false)
	a.blind = 0.45
	await _frames(2)
	await _shot("blinding")
	a.set_physics_process(true)
	a.blind = 0.0


func _move() -> void:
	# Погоня: герой пятится, глядя на ангела
	await _stage(Vector3(0, 0.05, -26), Vector3(0, 0, -36.0), 0)
	a.reset()
	a.global_position = Vector3(0, 0, -36.0)
	a._yaw = 0.0
	a._eye_t = 100.0
	a.start_chase()
	Input.action_press("move_back")
	var marks := [6.0, 4.2, 2.9]
	var n := 0
	var guard := 0.0
	while n < marks.size() and guard < 14.0:
		await process_frame
		guard += root.get_process_delta_time()
		p.set_look(0.0, deg_to_rad(6.0))
		if p.global_position.distance_to(a.global_position) < marks[n]:
			n += 1
			await _shot("chase_%d" % n)
	Input.action_release("move_back")
	# Касание: оборачивается
	lvl.set_physics_process(true)
	p.set_look(PI, 0.0)
	var t := 0.0
	var k := 0
	while not lvl.veil.busy and t < 6.0:
		await process_frame
		t += 0.016
	for i in 6:
		await create_timer(0.27).timeout
		await _shot("touch_%d" % (i + 1))
