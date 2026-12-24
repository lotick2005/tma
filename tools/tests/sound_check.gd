extends SceneTree
## godot --headless --fixed-fps 60 --path . -s tools/tests/sound_check.gd
## Звуки игры: 1) всё, что в реестре, загружается — с «Новыми звуками» и без; 2) каждое имя, которое код просит
## у AudioManager, есть в реестре; 3) шестой набор звучит на своих местах: действие в игре → нужный звук,
## а с выключенным переключателем — прежний (или тишина).

var failed := 0
var am: Node
var lvl: Node
var pl: Node


func _initialize() -> void:
	_run()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1


## Звуки, запущенные действием: «имя:файл» (3D — SoundEmitter, не из точки — плеер с потоком).
func heard(action: Callable, wait := 0.0) -> Array:
	# Одинаковых звуков сразу — не больше MAX_SAME_3D: чужие (святой бьёт камнем, шорох ткани) заняли бы очередь
	am.stop_one_shots()
	await process_frame
	var before := {}
	for n in _players():
		before[n] = true
	await action.call()
	if wait > 0.0:
		await create_timer(wait).timeout
	var out := []
	for n in _players():
		if not before.has(n):
			out.append(_label(n))
	return out


func _players() -> Array:
	return am._scene_root().find_children("*", "", true, false).filter(func(n: Node) -> bool:
		# По свойству, а не по имени узла: у второго такого же звука Godot имя меняет
		return ("sound_name" in n or n is AudioStreamPlayer) and not n.is_queued_for_deletion())


func _label(n: Node) -> String:
	if "sound_name" in n:
		var s: AudioStream = n.main.stream if n.main else null
		# У процедурной заглушки файла нет
		return "%s:%s" % [n.sound_name, s.resource_path.get_file() if s and s.resource_path != "" else "?"]
	return "2d:" + (n.stream.resource_path.get_file() if n.stream else "?")


func has(list: Array, part: String) -> bool:
	return list.any(func(s: String) -> bool: return s.contains(part))


func _registry() -> void:
	for mode in [true, false]:
		am.set_new_sounds(mode)
		var bad := []
		for n in am.REG.SOUNDS:
			for s in am._variants(n):
				if s == null or s.get_length() <= 0.0:
					bad.append(n)
			if am._variants(n).is_empty():
				bad.append(n)
		check(bad.is_empty(), "реестр загружается, новые звуки %s: %s" % ["вкл" if mode else "выкл", bad])
	am.set_new_sounds(true)
	var rx := RegEx.create_from_string("(?:play_3d|play_2d|add_emitter|get_stream|entry)\\(\\s*\"([a-z0-9_]+)\"")
	var miss := []
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			for m in rx.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
				if not am.REG.SOUNDS.has(m.get_string(1)):
					miss.append(f + ":" + m.get_string(1))
	check(miss.is_empty(), "все имена из кода есть в реестре: %s" % [miss])


## Действие, что должно прозвучать с новыми и что — со старыми ("" — тишина).
func _case(label: String, action: Callable, want: String, old: String, reset := Callable(), wait := 0.0) -> void:
	for mode in [true, false]:
		am.set_new_sounds(mode)
		var h: Array = await heard(action, wait)
		var w := want if mode else old
		check(has(h, w) if w != "" else h.is_empty(), "%s, новые %s → %s" % [label, "вкл" if mode else "выкл", h])
		if reset.is_valid():
			await reset.call()
	am.set_new_sounds(true)


func _run() -> void:
	await process_frame
	am = root.get_node("AudioManager")
	var gs := root.get_node("GameState")
	gs.intro_done = true
	gs.clicked_once = true
	am.unlock()
	_registry()
	lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(lvl)
	current_scene = lvl
	for i in 40:
		await process_frame
	paused = false
	am.false_alarms_enabled = false
	pl = lvl._player
	pl.locked = false
	gs.god_mode = true
	var yard: Node = lvl._yard

	gs.has_lamp = true
	pl.set_lamp(false, true)
	var f := func() -> void:
		var e := InputEventAction.new()
		e.action = "lamp_toggle"
		e.pressed = true
		pl._unhandled_input(e)
		await create_timer(0.7).timeout
	# Короткие звуки за 0,7 с успевают отыграть — считаем сразу
	var f_now := func() -> void:
		var e := InputEventAction.new()
		e.action = "lamp_toggle"
		e.pressed = true
		pl._unhandled_input(e)
	var settle := func() -> void: await create_timer(0.7).timeout
	am.set_new_sounds(true)
	var h: Array = await heard(f_now)
	check(has(h, "lamp_on"), "F, достал → %s" % [h])
	await settle.call()
	h = await heard(f_now)
	check(has(h, "lamp_off"), "F, убрал → %s" % [h])
	await settle.call()
	am.set_new_sounds(false)
	h = await heard(f)
	check(not has(h, "lamp"), "F, новые выкл → тишина %s" % [h])
	am.set_new_sounds(true)
	pl.set_lamp(false, true)

	var hands: Node = pl.hands()
	await _case("бросок", func() -> void:
		hands._throw = hands.Throw.CHARGE
		hands.release_throw(), "throw_swing", "", func() -> void: hands._throw = hands.Throw.NONE)
	hands._throw = hands.Throw.NONE

	await _case("под стол", func() -> void: yard._enter("table", pl.global_position, 0.38), "hide_in", "", func() -> void: yard.leave())
	am.set_new_sounds(true)
	yard._enter("chest", yard.chest.global_position, 0.71)
	h = await heard(func() -> void: yard.use("exit"))
	check(has(h, "hide_out") and has(h, "chest_lid_close"), "из сундука → %s" % [h])
	h = await heard(func() -> void: yard._enter("chest", yard.chest.global_position, 0.71))
	check(has(h, "hide_in") and has(h, "chest_lid_open"), "в сундук → %s" % [h])
	yard.leave()

	h = await heard(func() -> void: yard._break_slats())
	check(has(h, "boards_break"), "доски → %s" % [h])
	yard.stage = yard.Stage.FITTED
	h = await heard(func() -> void: yard.use("turn"))
	check(has(h, "well_winch"), "ворот → %s" % [h])
	h = await heard(func() -> void: yard.restore_key())
	check(has(h, "well_bucket"), "ведро → %s" % [h])

	var ref: Node = lvl.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "targets" in n and "screens" in n)[0]
	for mode in [true, false]:
		am.set_new_sounds(mode)
		ref._ring = 0.0
		h = await heard(func() -> void: ref._strike("bronze_pan"))
		check(has(h, "bronze_pan:" if mode else "bolt_clank:"), "чаша, новые %s → %s" % ["вкл" if mode else "выкл", h])
		await create_timer(1.8).timeout
	am.set_new_sounds(true)

	var siege: Node = lvl.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "visitor" in n and n.has_method("_knock"))[0]
	await _case("ладонью в дверь", func() -> void: siege._knock(), "door_palm:", "thud_far:thud_far_0", func() -> void: await create_timer(1.3).timeout)

	for pair in [["whisper", "whisper_0", "whisper:?"], ["alarm_distant_thud", "thud_far_new", "alarm_distant_thud:?"], ["body_fall", "body_fall_new", "body_fall_0"],
			["grab", "grab_new", "grab_0"], ["hit_wet", "hit_wet_new", "hit_wet_0"], ["wood_fall", "wood_fall_new", "wood_fall_0"],
			["angel_scrape", "angel_scrape_0", "shuffle"], ["angel_wings_near", "angel_wings_near_0", "cloth_rustle"],
			["key_in_jar", "key_in_jar_0", "bolt_clank"]]:
		await _case(pair[0], func() -> void: am.play_3d(pair[0], pl.global_position), pair[1], pair[2])

	# Через load: класс по имени собрался бы раньше автозагрузок, а меню зовёт AudioManager
	var ml: Node = (load("res://scripts/menu_list.gd") as GDScript).new()
	lvl.add_child(ml)
	ml.setup(["а", "б"], 20, 20)
	var key := func(code: int) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = true
		ml._input(e)
	h = await heard(key.bind(KEY_S))
	check(has(h, "menu_move"), "меню: ниже → %s" % [h])
	h = await heard(key.bind(KEY_ENTER))
	check(has(h, "menu_select"), "меню: выбрал → %s" % [h])
	await _angel()
	print("провалов: ", failed)
	quit(1 if failed else 0)


## Ангел: глаз, малые крылья, начало погони, хор после переключения.
func _angel() -> void:
	lvl.queue_free()
	await process_frame
	lvl = (load("res://scenes/levels/test_angel.tscn") as PackedScene).instantiate()
	root.add_child(lvl)
	current_scene = lvl
	for i in 20:
		await process_frame
	paused = false
	var a: Node = get_first_node_in_group("angels")
	await _case("глаз открылся", func() -> void: a._start_eye(a.Eye.OPEN), "angel_open:angel_open_0", "angel_strike:toll_low")
	await _case("малое крыло", func() -> void: a._on_lid(1), "angel_lid:angel_lid_0", "cloth_rustle:cloth_rustle_")
	a.reset()
	var h: Array = await heard(func() -> void: a.start_chase())
	check(has(h, "angel_strike:toll_low") and not has(h, "angel_open"), "погоня началась → %s" % [h])
	for mode in [false, true]:
		am.set_new_sounds(mode)
		var ok: bool = a._chord.all(func(em: Node) -> bool: return (em.main.stream.resource_path == "") != mode)
		check(ok, "хор ангела, новые %s — поток сменился" % ["вкл" if mode else "выкл"])
	check(a._wings_snd.is_playing(), "крылья ангела звучат после переключения")
