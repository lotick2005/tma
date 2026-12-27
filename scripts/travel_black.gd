class_name TravelBlack
extends CanvasLayer
## Чернота между уровнями: висит на корне дерева и переживает смену сцены. Новый уровень снимает её сам (uncover).
## show_title() — вместо следующего уровня: название и «В главное меню (ПКМ)».

const GROUP := "travel_black"

var _can_leave := false


static func cover(tree: SceneTree) -> TravelBlack:
	var old := tree.get_first_node_in_group(GROUP)
	if old:
		return old
	var b := TravelBlack.new()
	b.layer = 11
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.add_to_group(GROUP)
	var rect := ColorRect.new()
	rect.name = "Black"
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rect)
	tree.root.add_child(b)
	return b


## Снять черноту за time секунд.
static func uncover(tree: SceneTree, time := 0.0) -> void:
	var b := tree.get_first_node_in_group(GROUP) as TravelBlack
	if b == null:
		return
	b.remove_from_group(GROUP)
	if time <= 0.0:
		b.queue_free()
		return
	var tw := b.create_tween()
	tw.tween_property(b.get_node("Black"), "modulate:a", 0.0, time)
	tw.tween_callback(b.queue_free)


## Название, через паузу — «В главное меню (ПКМ)». Игра на паузе, звука нет.
func show_title() -> void:
	for cts in get_tree().get_nodes_in_group("click_to_start"):
		cts.blocked = true
	# Esc в последние полторы секунды: экран паузы, закрываясь, снимает свою паузу — ставим нашу после него
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var title := _line(UIFonts.GAME_TITLE, 96.0, UIFonts.TITLE_SIZE, UIFonts.BONE)
	title.add_theme_font_override("font", UIFonts.TITLE_FONT)
	title.size.y = 32.0
	UIFonts.add_subtitle(title)
	var again := _line("В главное меню (ПКМ)", 196.0, UIFonts.TEXT, Color(1.0, 0.8, 0.5))
	await _wait(2.0)
	await _fade(title, 2.0)
	await _wait(2.0)
	await _fade(again, 1.0)
	_can_leave = true


func _input(event: InputEvent) -> void:
	if not _can_leave:
		return
	var rmb := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
	if rmb or event.is_action_pressed("interact"):
		_can_leave = false
		get_viewport().set_input_as_handled()
		GameState.to_main_menu()
		queue_free()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _fade(node: Control, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 1.0, time)
	await tw.finished


func _line(text: String, y: float, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0.0, y)
	l.size = Vector2(320.0, 20.0)
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l
