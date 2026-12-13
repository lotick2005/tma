extends SceneTree
## godot --fixed-fps 30 -s tools/tests/qa_polish13.gd
const OUT := "docs/qa/polish13/"
func _initialize() -> void:
	_run()

func _shot(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + id + ".png")
	print("SHOT ", id)

func _key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)

func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i(320, 240)
	change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
	await scene_changed
	var lvl = current_scene
	await create_timer(0.6).timeout
	await _shot("menu")
	_key(KEY_ENTER)
	lvl._menu._t = 39.0
	await _shot("menu_side")
	_key(KEY_S)
	_key(KEY_ENTER)
	_key(KEY_W)
	_key(KEY_ENTER)
	await _shot("controls")
	_key(KEY_ENTER)
	_key(KEY_S)
	_key(KEY_ENTER)
	_key(KEY_4)
	await create_timer(6.0).timeout
	var pl = lvl._player
	for s in lvl._saints:
		s.process_mode = Node.PROCESS_MODE_DISABLED
	root.get_node("GameState").has_lamp = true
	pl.set_lamp(true, true)
	pl.teleport(lvl.cell_point(18, 92) + Vector3.UP * 0.1, 0.0, -0.78)
	await create_timer(0.8).timeout
	await _shot("ash")
	var lamp: Node3D = pl.get_node("Body/OilLamp")
	var cam := Camera3D.new()
	cam.near = 0.01
	cam.fov = 40.0
	cam.cull_mask = 0xFFFFF
	lvl.add_child(cam)
	var light := OmniLight3D.new()
	light.light_energy = 0.55
	light.omni_range = 1.5
	cam.add_child(light)
	var offsets := [Vector3(0.32, 0.02, 0.0), Vector3(-0.3, 0.05, 0.05), Vector3(0.05, -0.3, 0.12)]
	pl.set_look(0.0, -0.25)
	await create_timer(0.7).timeout
	for i in 3:
		cam.look_at_from_position(lamp.global_position + offsets[i], lamp.global_position + Vector3.DOWN * 0.03)
		cam.make_current()
		await _shot("lamp%d" % i)
	cam.queue_free()
	pl.eye_camera().make_current()
	pl.teleport(lvl.cell_point(20, 181) + Vector3.UP * 0.1, 0.0, -0.1)
	await create_timer(0.4).timeout
	print("BEFORE ", lvl._first_scene)
	pl.set_look(0.22, -0.08)
	Input.action_press("move_forward")
	for i in 90:
		await process_frame
		if lvl._first_scene:
			break
	Input.action_release("move_forward")
	print("TRIGGER ", lvl._first_scene, " distance ", pl.global_position.distance_to(lvl._first_mouth()))
	await _shot("trigger")
	await create_timer(1.0).timeout
	root.get_node("Cutscenes").skip()
	await create_timer(1.0).timeout
	var jug = lvl._lure_jug
	if is_instance_valid(jug):
		pl.teleport(jug.global_position + Vector3(0, 0.1, 0.5), 0.0, -1.23)
		await create_timer(0.3).timeout
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = true
		root.push_input(click)
		click.pressed = false
		root.push_input(click)
		pl.teleport(lvl.cell_point(20, 178) + Vector3.UP * 0.1, 0.0, -0.22)
		await create_timer(0.4).timeout
		print("MARK ", is_instance_valid(lvl._lure_mark))
		await _shot("mark")
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click)
		await create_timer(0.4).timeout
		click.pressed = false
		root.push_input(click)
		await create_timer(1.0).timeout
		print("AFTER THROW ", is_instance_valid(lvl._lure_mark))
	pl.teleport(lvl._gate_point + Vector3(0, 0.1, 1.6), 0.0, 0.0)
	await create_timer(0.6).timeout
	lvl._on_exit_body_entered(pl)
	for i in 600:
		await process_frame
		var cross = lvl.get_node_or_null("CrossSilhouette")
		if cross and cross.visible:
			print("CROSS ", cross.global_position, " eye ", pl.eye_camera().global_position)
			await _shot("edge")
			await create_timer(2.4).timeout
			await _shot("rise")
			await create_timer(2.7).timeout
			await _shot("cross")
			break
	quit()
