extends SceneTree
## godot --fixed-fps 30 -s tools/tests/notes_check.gd (дисплей нужен для захвата мыши)
const DATA := preload("res://data/notes/notes.gd")
const CAMP := preload("res://data/level_2_camp.gd")
const CAMP_PROPS := preload("res://data/props_camp.gd")
var errors := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, msg: String) -> void:
	if not ok:
		errors += 1
		print("FAIL ", msg)

func _press(key := 0) -> void:
	for down in [true, false]:
		var ev: InputEvent
		if key:
			ev = InputEventKey.new()
			ev.physical_keycode = key
			ev.keycode = key
		else:
			ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_RIGHT
			ev.position = Vector2(48, 155)
		ev.pressed = down
		root.push_input(ev, true)

func _run() -> void:
	await process_frame
	if DisplayServer.get_name() == "headless":
		printerr("Нужен дисплей с захватом мыши. Запуск через xvfb-run -a godot --fixed-fps 30 -s tools/tests/notes_check.gd")
		quit(2)
		return
	root.content_scale_size = Vector2i(320, 240)
	RenderingServer.render_loop_enabled = false
	var gs := root.get_node("GameState")
	# Записки и надписи уровня 2 проверяет camp_check.gd
	var other := {}
	for e: Array in CAMP.NOTES:
		other[e[0]] = true
	for kind: String in CAMP_PROPS.PROPS:
		if CAMP_PROPS.PROPS[kind].has("sign"):
			other[CAMP_PROPS.PROPS[kind].sign[0]] = true
	for menu in [true, false]:
		gs.intro_done = not menu
		gs.clicked_once = not menu
		change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
		await scene_changed
		var lvl := current_scene
		if menu:
			_press()
			_check(gs.clicked_once and not lvl._menu.is_starting(), "первый клик")
			_press(KEY_ENTER)
			await create_timer(2.1).timeout
			_press(KEY_4)
			for i in 180:
				if gs.intro_done and not lvl._player.locked:
					break
				await process_frame
			_check(gs.intro_done and lvl._menu == null, "после Начать")
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		await process_frame
		if lvl._notes == null:
			printerr("Не удалось перейти к игре")
			quit(1)
			return
		var ui = lvl._notes_ui
		var cam: Camera3D = lvl._player.eye_camera()
		var seen := {}
		for item in lvl._notes._items:
			var id: String = item[0]
			seen[id] = true
			var target: Vector3 = item[1].global_position + Vector3.UP * 0.04
			var normal: Vector3 = item[1].get_meta("normal", Vector3.UP)
			for skip in [false, true]:
				gs.read_notes.erase(id)
				gs.read_signs.erase(id)
				cam.look_at_from_position(target + normal * 0.32 + Vector3.RIGHT * 0.03, target)
				_press()
				_check(paused and ui.is_open() and ui._orig_box.is_visible_in_tree() and ui._text.text == DATA.NOTES.get(id, DATA.SIGNS.get(id, {})).text, id + " открыть")
				if not ui.is_open():
					continue
				await process_frame
				_check(ui._orig.size.x <= ui._body_w and ui._orig.size.y <= ui._body_h, id + " оригинал внутри поля")
				if skip:
					_press()
				else:
					await create_timer(3.0).timeout
				_check(ui._mat_ru.get_shader_parameter("t") == 1.0 and not ui._orig_box.visible and ui._text.is_visible_in_tree(), id + " перевод")
				for page in ui._pages.size():
					_check(ui._page_i == page and paused, id + " страница")
					_press()
				_check(not paused and not ui.is_open(), id + " закрыть")
				if paused:
					quit(1)
					return
		for id: String in DATA.NOTES.keys() + DATA.SIGNS.keys():
			_check(seen.has(id) != other.has(id), "на уровне нет записки " + id if not other.has(id) else "записка уровня 2 на уровне 1: " + id)
		print("Меню ", menu, " проверено ", seen.size())
	unload_current_scene()
	var audio = root.get_node("AudioManager")
	audio.stop_one_shots()
	for key in audio._layers.keys():
		audio.clear_layer(key, 0.01)
	await create_timer(0.5).timeout
	# Звуковой поток освобождает воспроизведение в реальном времени даже с --fixed-fps.
	OS.delay_msec(120)
	await process_frame
	print("NOTES: ошибок ", errors)
	quit(int(errors > 0))
