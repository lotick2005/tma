extends SceneTree
## godot --fixed-fps 60 -s tools/tests/voice_check.gd
const OUT := "/tmp/voice/"
var failed := 0
var render := DisplayServer.get_name() != "headless"
var lvl
var pl
var house


func _initialize() -> void:
	_run()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1


func _shot(id: String) -> void:
	if render:
		RenderingServer.render_loop_enabled = true
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT + id + ".png")
		RenderingServer.render_loop_enabled = false


func _use(point: Vector3) -> void:
	await physics_frame
	await physics_frame
	var angles: Vector2 = pl.look_at_angles(point)
	pl.set_look(angles.x,angles.y)
	print("ACTION ", lvl._keys._target())
	if render:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = true
		root.push_input(click)
		click.pressed = false
		root.push_input(click)
	else:
		lvl._keys.interact()


func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i(320,240)
	RenderingServer.render_loop_enabled = false
	var gs = root.get_node("GameState")
	gs.intro_done = true
	change_scene_to_file("res://scenes/levels/level_1_western_street.tscn")
	await scene_changed
	lvl = current_scene
	for i in 12:
		await physics_frame
	paused = false
	pl = lvl._player
	house = lvl._voice
	for s in lvl._saints:
		s.process_mode = Node.PROCESS_MODE_DISABLED
	lvl.get_node("ClickToStart").blocked = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var first := InputEventMouseButton.new()
	first.button_index = MOUSE_BUTTON_LEFT
	first.pressed = true
	root.push_input(first)
	first.pressed = false
	root.push_input(first)
	pl.locked = false
	gs.has_lamp = true
	pl.set_lamp(true,true)
	var door: Vector3 = house.global_position
	check(house.bed != Vector3.ZERO,"bed placed")
	var items := {}
	for e in lvl._placer.placed:
		var at: Vector3 = e[1].origin
		if at.distance_to(house.passage) < 6.0:
			items[e[0]] = at
	for k in ["shroud_pile","lamp_floor","blood_steps"]:
		check(items.has(k), k)
	var jug := false
	for b in lvl._phys.bodies:
		if b.kind == "jug_small" and b.global_position.distance_to(lvl.cell_point(house.H.jug.x,house.H.jug.y)) < 1:
			jug = true
	check(jug,"throwable jug")
	pl.teleport(door + Vector3.BACK*1.35,0)
	await create_timer(0.25).timeout
	check(house.phase == house.Phase.CALL,"call")
	await _shot("door")
	await create_timer(house.timer+0.12).timeout
	check(house.phase == house.Phase.KNOCK,"knock")
	await create_timer(0.65).timeout
	check(house.phase == house.Phase.PLEA,"plea")
	var phrase: String = house.caption.text
	var src = house.emitter
	var clip = src.main.stream if is_instance_valid(src) else null
	await _use(door + Vector3.UP*1.1)
	await create_timer(0.6).timeout
	check(house.phase == house.Phase.OPEN and house.caption.text == "" and not is_instance_valid(src),"silence")
	pl.set_look(0,-0.5)
	Input.action_press("move_forward")
	for i in 180:
		await physics_frame
		if pl.global_position.z < house.passage.z+0.18:
			break
	Input.action_release("move_forward")
	await _shot("linen")
	check(house.crossed,"walk through door")
	check(house.saint == null,"empty passage")
	pl.set_look(PI/2,-0.5)
	await _shot("trail")
	Input.action_press("move_forward")
	for i in 300:
		await physics_frame
		if pl.global_position.x < house.passage.x-2.0:
			break
	Input.action_release("move_forward")
	check(house.phase == house.Phase.DELAY,"walk into back room")
	await _shot("exit")
	pl.set_look(-PI/2,0)
	await create_timer(maxf(0.01, house.timer-0.25)).timeout
	check(house.saint == null,"silent first three seconds")
	await create_timer(0.45).timeout
	if not house.saint:
		check(false,"saint enters")
		quit(1)
		return
	var sn = house.saint
	# Входит с улицы через входную дверь: в момент появления его не видно из дальней комнаты.
	check(house.phase == house.Phase.APPROACH and sn.global_position.distance_to(house.outside) < 0.3,"enters from street")
	var cam = pl.eye_camera()
	var seen := false
	for h in [0.3,1.0,1.6]:
		var pt: Vector3 = sn.global_position + Vector3.UP*h
		if cam.is_position_in_frustum(pt):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position,pt,1,[pl.get_rid()])
			if cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				seen = true
	check(not seen,"no pop-in")
	check(house.caption.text == "","quiet approach")
	for i in 60*14:
		await physics_frame
		if house.phase == house.Phase.REPEAT:
			break
	check(house.phase == house.Phase.REPEAT and sn.global_position.distance_to(house.passage) < 2.0,"reaches passage")
	var stood: Vector3 = sn.global_position
	check(house.caption.text == phrase and phrase == house.H.plea,"same words")
	check(clip != null and is_instance_valid(house.emitter) and house.emitter.main.stream == clip,"one recording")
	check(not pl.locked and not paused,"free control")
	await _shot("voice")
	await create_timer(2.35).timeout
	check(sn.global_position.distance_to(stood)<0.05,"still")
	await create_timer(0.55).timeout
	check(sn.state == sn.State.CHASE,"chase")
	sn.process_mode = Node.PROCESS_MODE_DISABLED
	pl.set_lamp(false,true)
	pl.teleport(house.bed+Vector3.BACK*1.32,0)
	await _use(house.bed+Vector3.UP*0.34)
	check(pl.nook=="bed" and pl.concealed_from(sn.global_position),"under bed")
	await _shot("bed")
	await _use(house.bed)
	check(pl.nook=="","left bed")
	pl.teleport(house.passage+Vector3.LEFT*3.3,PI/2)
	sn.reset()
	sn.process_mode = Node.PROCESS_MODE_INHERIT
	sn.imitate(0.5,pl.global_position)
	var impact: Vector3 = house.passage+Vector3.RIGHT*3
	root.get_node("NoiseSystem").make_noise(impact,14.0,"impact",house)
	await create_timer(0.68).timeout
	check(sn.state == sn.State.INVESTIGATE and sn._noise == impact,"distracted by impact")
	check(house.phase == house.Phase.DONE,"one encounter")
	sn.process_mode = Node.PROCESS_MODE_DISABLED
	var siege = lvl._siege
	pl.teleport(siege.global_position + Vector3.BACK*2.0,0)
	await create_timer(0.3).timeout
	check(is_instance_valid(siege.visitor),"supper visitor")
	pl.teleport(siege.global_position + Vector3.BACK*4.4,0)
	await create_timer(15.0).timeout
	check(siege.knocks == 3 and is_instance_valid(siege.visitor),"visitor retreats after three knocks")
	if is_instance_valid(siege.visitor):
		await _shot("retreat")
		pl.teleport(siege.global_position + Vector3.FORWARD*0.8,0)
		await create_timer(0.25).timeout
		check(is_instance_valid(siege.visitor),"crossing threshold keeps visitor")
		pl.set_look(PI,0)
		await create_timer(7.0).timeout
		check(siege.finished and not is_instance_valid(siege.visitor),"offscreen departure")
	print("FAILED ",failed)
	unload_current_scene()
	var audio = root.get_node("AudioManager")
	audio.stop_one_shots()
	for key in audio._layers.keys():
		audio.clear_layer(key,0.01)
	await create_timer(3.0).timeout
	quit(int(failed>0))
