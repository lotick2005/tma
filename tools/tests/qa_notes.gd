extends SceneTree
## Этап «Записки: материалы, шрифты, оригиналы» — проверочные кадры экрана чтения.
## Запуск: xvfb-run -a <godot> --path . -s tools/tests/qa_notes.gd -- [папка]   (по умолчанию docs/qa/notes)
## Кадры: каждая записка уровня 1 — оригинал, растворение, перевод (обе страницы, где их две); журнал; подсказка
## «ПКМ — взять»; три надписи; название в конце демо. Экран игры 320×240, PNG увеличен ×2 без сглаживания.

const T := preload("res://data/notes/notes.gd")

var _lvl: Node3D
var _ui
var _dir := ""
var _n := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_dir = args[0] if args.size() > 0 else "docs/qa/notes"
	DirAccess.make_dir_recursive_absolute(_dir)
	var gs := root.get_node("/root/GameState")
	gs.intro_done = true
	_lvl = (load("res://scenes/levels/level_1_western_street.tscn") as PackedScene).instantiate()
	root.add_child(_lvl)
	for i in 60:
		await physics_frame
	for c in get_nodes_in_group("click_to_start"):
		c.queue_free()
	_ui = _lvl.get_node("NotesUI")
	await _wait(1.0)

	# Подсказка «ПКМ — взять»
	var hints = _lvl.get_node("Hints")
	hints.process_mode = Node.PROCESS_MODE_DISABLED
	var hl: Label = hints.get("_label")
	hl.text = "ПКМ — взять"
	hl.visible = true
	hl.modulate.a = 1.0
	await _save("Подсказка «ПКМ — взять»")
	hl.modulate.a = 0.0

	gs.read_notes.clear()
	for id: String in T.NOTES:
		var name: String = T.NOTES[id].get("title", id)
		_ui.open_note(id)
		await _wait(0.3)
		await _save("%s — оригинал" % name)
		await _wait(_ui.ORIG_HOLD - 0.3 + _ui.ORIG_FADE * 0.5)  # середина растворения
		await _save("%s — растворение" % name)
		await _wait(0.6)
		var pages: int = _ui.get("_pages").size()
		await _save("%s — перевод%s" % [name, ", стр. 1" if pages > 1 else ""])
		if pages > 1:
			_ui.call("_turn_page")
			await _wait(0.2)
			await _save("%s — перевод, стр. 2" % name)
		_ui.call("_close")
		await _wait(0.2)

	# Журнал (все шесть прочитаны) и перечитать из журнала — сразу русский
	_ui.set("_sel", 0)
	_ui.call("_fill_list")
	get_root_tree_pause(true)
	_ui.call("_show", 2)
	await _wait(0.2)
	await _save("Журнал")
	var first_id: String = gs.read_notes[0]
	_ui.call("_fill_page", first_id)
	_ui.call("_show", 3)
	await _wait(0.1)
	await _save("Из журнала — сразу перевод")
	_ui.call("_close")

	for id: String in T.SIGNS:
		_ui.open_note(id)
		await _wait(0.2)
		await _save("Надпись %s (%s)" % [id, T.SIGNS[id].material])
		_ui.call("_close")
		await _wait(0.1)

	# Название в конце демо
	var end: Node = load("res://scripts/demo_end.gd").new()
	root.add_child(end)
	await process_frame
	end.call("_build_screen")
	(end.get("_black") as ColorRect).color.a = 1.0
	for k in ["_title", "_sub", "_again"]:
		(end.get(k) as Control).modulate.a = 1.0
	await _wait(0.1)
	await _save("Конец демо: название")
	quit()


func get_root_tree_pause(p: bool) -> void:
	paused = p


func _wait(t: float) -> void:
	await create_timer(t, true).timeout


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	if img.get_width() <= 320:
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var path := "%s/%03d" % [_dir, _n]
	img.save_png(path + ".png")
	var f := FileAccess.open(path + ".txt", FileAccess.WRITE)
	f.store_string(label)
	f.close()
	_n += 1
