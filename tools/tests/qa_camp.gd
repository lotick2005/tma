extends SceneTree
## Кадры уровня 2 (лагерь) из глаз героя.
## Запуск: xvfb-run -a <godot> --path . --fixed-fps 30 -s tools/tests/qa_camp.gd -- <папка> [начало|лагерь|общий]
## «начало» — холм, катсцена, вопрос сотнику; «лагерь» — точки по пути к воротам; «общий» — сверху без тумана (отладка);
## «дела» — кто чем занят, вблизи и на свету (проверка клипов); «сбор» — рог, строй, ворота; «точка x,z,x2,z2,высота,свет(0/1),глаза» … — свои точки (сколько угодно).

var _out := ""
var _n := 0
var _lvl: Node
var _pl: Node
var _worst := [0, 0]


func _initialize() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(label: String) -> void:
	_n += 1
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(960, 720, Image.INTERPOLATE_NEAREST)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_worst = [maxi(_worst[0], tris), maxi(_worst[1], calls)]
	RenderingServer.render_loop_enabled = false
	img.save_png("%s/%02d_%s.png" % [_out, _n, label])
	print("  кадр %02d %s: треугольников %d, вызовов %d" % [_n, label, tris, calls])


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "docs/qa/level2"
	var mode: String = args[1] if args.size() > 1 else "начало"
	DirAccess.make_dir_recursive_absolute(_out)
	# Рисуются только кадры снимков: без видеокарты остальные съедают почти всё время. Нужен --fixed-fps; если в игре
	# появятся частицы на видеокарте — убрать.
	RenderingServer.render_loop_enabled = false
	root.get_node("/root/GameState").clicked_once = true
	root.get_node("/root/AudioManager").unlock()
	change_scene_to_file("res://scenes/levels/level_2_camp.tscn")
	await _frames(2)
	_lvl = current_scene
	_lvl.get_node("ClickToStart").blocked = true
	_pl = _lvl.get_node("Player")
	match mode:
		"начало":
			await _opening()
		"лагерь":
			await _camp()
		"точка":
			await _skip_opening()
			root.get_node("/root/GameState").god_mode = true
			for i in range(2, args.size()):
				var v := args[i].split_floats(",")
				await _view(Vector2(v[0], v[1]), Vector2(v[2], v[3]), str(i), v[5] > 0.5 if v.size() > 5 else false,
					v[4] if v.size() > 4 else 1.2, v[6] if v.size() > 6 else 1.6)
		"сбор":
			await _muster()
		"дела":
			await _acts()
		_:
			await _plan()
	print("больше всего треугольников %d, вызовов %d" % _worst)
	quit()


func _skip_opening() -> void:
	await _frames(20)
	root.get_node("/root/Cutscenes").skip()
	while not _lvl.opening.done:
		await process_frame
	await _frames(5)


func _opening() -> void:
	var op = _lvl.opening
	var cs = root.get_node("/root/Cutscenes")
	var t := 0.0
	# Времена — от начала катсцены (data/cutscenes/crucifixion.gd)
	var marks := [[2.6, "чернота"], [4.7, "очнулся"], [6.8, "лежит_за_гребнем"], [9.2, "ползёт"], [11.6, "у_гребня"], [15.2, "приглядывается"],
		[17.9, "крест"], [20.8, "снизу_чёрное_солнце"], [23.6, "снизу"], [25.6, "рука_и_молоток"], [26.4, "рука_и_молоток_2"], [27.2, "рука_и_молоток_3"],
		[29.4, "удары_кончились"], [31.6, "лицо_к_холму"], [32.8, "две_секунды"], [35.0, "встают"], [37.4, "уходят"]]
	while not op.done:
		await process_frame
		t += 1.0 / 30.0
		if marks.size() and t >= float(marks[0][0]):
			await _shot(marks.pop_front()[1])
	await _frames(20)
	await _shot("управление_вернулось")
	# К кресту
	var man: Vector3 = op.man.global_position
	var front: Vector3 = -op.man.global_basis.z
	_pl.crouch(false)
	_pl.set_lamp(true, true)
	_pl.teleport(man + front * 6.0 + Vector3.UP * 0.2, atan2(front.x, front.z))
	await _frames(60)
	await _shot("подходит_к_кресту")
	_pl.teleport(man + front * 2.1 + Vector3.UP * 0.1, atan2(front.x, front.z), 0.35)
	await _frames(40)
	await _shot("можно_спросить")
	op.try_ask()
	await _frames(40)
	await _shot("вопросы")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_S
	key.keycode = KEY_S
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(4)
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(30)
	await _shot("спросил")
	await _frames(85)
	await _shot("ответ")
	while op.asking and cs._subtitle.text != _lvl.D.LAST_WORDS:
		await process_frame
	await _frames(45)
	await _shot("последние_слова")
	while not op.man.dead:
		await process_frame
	await _frames(100)
	await _shot("умер")


## Точки пути: [где стоит, куда смотрит (точка), подпись, светильник].
func _camp() -> void:
	await _skip_opening()
	for sn in _lvl.saints():
		sn.set_physics_process(true)
	root.get_node("/root/GameState").god_mode = true
	for e: Array in _lvl.D.QA_VIEWS:
		await _view(e[0], e[1], e[2], e[3], e[4] if e.size() > 4 else 1.2)


func _view(from: Vector2, look: Vector2, label: String, lamp: bool, high: float, eyes := 1.6) -> void:
	var at: Vector3 = _lvl.on_ground(from) + Vector3.UP * (eyes - 1.6)
	var to: Vector3 = _lvl.on_ground(look) + Vector3.UP * high
	_pl.set_lamp(lamp, true)
	var d := to - (at + Vector3.UP * 1.6)
	_pl.teleport(at + Vector3.UP * 0.05, atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await _frames(24)
	await _shot(label)


## Рог на плацу: снял, трубит, святые в строю; потом ворота.
func _muster() -> void:
	await _skip_opening()
	var h: Vector3 = _lvl.D.MUSTER.horn
	_pl.teleport(Vector3(h.x + 0.2, h.y + 0.05, h.z + 1.5), 0.0, -0.1)
	await _frames(30)
	await _shot("у_рога")
	_lvl.use.blow()
	for t: float in [0.3, 0.6, 1.0, 1.4, 1.8, 2.2, 3.0, 6.6, 7.7, 8.1, 9.2]:
		await _frames(int(60.0 * (t - _t)))
		_t = t
		await _shot("рог_%.1f" % t)
	for i in 5:
		await _frames(150)
		await _shot("сходятся_%d" % i)
	while not _lvl.people.in_ranks:
		await process_frame
	await _shot("строй_с_помоста")
	await _view(Vector2(41.5, -27.0), Vector2(35.0, -31.0), "строй_сбоку", false, 1.0)
	await _view(Vector2(35.2, -23.0), Vector2(35.2, -31.0), "строй_сзади", false, 1.0)
	await _view(Vector2(37.0, -9.0), Vector2(37.1, 2.0), "ворота_свободны", false, 1.2)
	await _view(Vector2(37.0, 0.4), Vector2(37.1, 6.0), "вторая_дверь", false, 1.2)


var _t := 0.0


## Святые за делом: свободная камера, свой свет, туман убран. По шесть кадров на сценку.
func _acts() -> void:
	await _skip_opening()
	root.get_node("/root/GameState").god_mode = true
	var pp = _lvl.people
	_lvl.set_process(false)
	pp.set_range(60.0)
	var ps = load("res://scripts/psx_material.gd")
	ps.set_global("psx_fog_start", 30.0)
	ps.set_global("psx_fog_end", 60.0)
	var cam := Camera3D.new()
	_lvl.add_child(cam)
	cam.fov = 45.0
	cam.current = true
	var lamp := OmniLight3D.new()
	_lvl.add_child(lamp)
	lamp.omni_range = 9.0
	lamp.light_energy = 2.2
	lamp.light_color = Color(1.0, 0.82, 0.62)
	var strip := func(label: String, step: int, from: Callable, to: Callable) -> void:
		for k in 6:
			for i in step:
				await physics_frame
			var a: Vector3 = from.call()
			cam.look_at_from_position(a, to.call())
			lamp.position = a + Vector3.UP * 0.4
			await _shot("%s_%d" % [label, k])
	for i in 4:
		pp.saints[i].process_mode = Node.PROCESS_MODE_DISABLED
		pp.saints[i].visible = false
	var fix := func(v: Vector3) -> Callable: return func() -> Vector3: return v
	await strip.call("одеяла", 70, fix.call(Vector3(15.9, 1.5, -34.65)), fix.call(Vector3(13.4, 0.35, -35.7)))
	await strip.call("моет", 45, fix.call(Vector3(18.9, 0.95, -11.35)), fix.call(Vector3(17.3, 0.15, -10.0)))
	await strip.call("полощет", 45, fix.call(Vector3(17.6, 0.7, -6.6)), fix.call(Vector3(18.9, 0.1, -8.4)))
	await strip.call("у_света", 60, fix.call(Vector3(37.1, 1.5, 1.2)), fix.call(Vector3(36.9, 0.8, -2.0)))
	pp._start_drag()
	var c := func() -> Vector3: return pp.dragger.global_position + Vector3.UP * 0.5
	await strip.call("тащит", 24, func() -> Vector3: return c.call() + Vector3(1.7, 0.45, 0.5), func() -> Vector3: return c.call() + Vector3(0.0, -0.1, -0.5))
	for i in 4:
		pp.saints[i].process_mode = Node.PROCESS_MODE_INHERIT
		pp.saints[i].visible = true
	pp.muster()
	while not pp.in_ranks:
		await physics_frame
	await strip.call("строй", 60, fix.call(Vector3(36.6, 1.5, -34.2)), fix.call(Vector3(35.0, 0.9, -31.2)))


func _plan() -> void:
	await _skip_opening()
	var ps = load("res://scripts/psx_material.gd")
	_lvl.set_process(false)
	ps.set_global("psx_fog_start", 200.0)
	ps.set_global("psx_fog_end", 300.0)
	var env: Environment = _lvl.get_node("WorldEnvironment").environment
	env.ambient_light_energy = 1.2
	env.ambient_light_color = Color.WHITE
	var cam := Camera3D.new()
	_lvl.add_child(cam)
	cam.far = 300.0
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 52.0
	cam.position = Vector3(20.0, 60.0, -20.0)
	cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	cam.current = true
	await _frames(5)
	await _shot("план")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60.0
	for v: Array in [[Vector3(-12, 14, -44), Vector3(14, 0, -18)], [Vector3(52, 12, -42), Vector3(24, 0, -16)], [Vector3(20, 16, -46), Vector3(22, 0, -10)],
			[Vector3(-3, 9, -8), Vector3(12, 0, -20)]]:
		cam.look_at_from_position(v[0], v[1])
		await _frames(3)
		await _shot("общий")
